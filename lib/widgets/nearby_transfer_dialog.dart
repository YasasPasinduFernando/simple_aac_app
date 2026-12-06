import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/nearby_sharing_service.dart';
import '../utils/nearby_sharing_strings.dart';
import 'dialog_scrollbar.dart';

enum _NearbyUiPhase {
  checking,
  needsSetup,
  discovering,
  empty,
  advertising,
  connecting,
  confirmCode,
  awaitingOfferConsent,
  transferring,
  completed,
  error,
}

/// Direct device-to-device transfer dialog using Google Nearby Connections (P2P_POINT_TO_POINT).
/// Sender mode returns `true` on successful send; Receiver mode returns the received staged `File`.
class NearbyTransferDialog extends StatefulWidget {
  final bool isSender;
  final String? filePathToSend;
  final String title;
  final String subtitle;
  final String language;
  final NearbyTransferOffer? offer;
  final VoidCallback? onFallbackShareAsFile;

  @visibleForTesting
  static Stream<NearbyEvent>? eventsOverride;

  @visibleForTesting
  static Duration scanTimeout = const Duration(seconds: 20);

  const NearbyTransferDialog({
    Key? key,
    required this.isSender,
    this.filePathToSend,
    required this.title,
    required this.subtitle,
    this.language = 'en',
    this.offer,
    this.onFallbackShareAsFile,
  }) : super(key: key);

  static Future<bool?> showSend(
    BuildContext context, {
    required String filePath,
    required String title,
    String language = 'en',
    NearbyTransferOffer? offer,
    VoidCallback? onFallbackShareAsFile,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NearbyTransferDialog(
        isSender: true,
        filePathToSend: filePath,
        title: 'Share Nearby',
        subtitle: title,
        language: language,
        offer: offer,
        onFallbackShareAsFile: onFallbackShareAsFile,
      ),
    );
  }

  static Future<File?> showReceive(
    BuildContext context, {
    String language = 'en',
  }) {
    return showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NearbyTransferDialog(
        isSender: false,
        title: 'Receive Nearby',
        subtitle: 'Accept a direct transfer from another Simple AAC device',
        language: language,
      ),
    );
  }

  @override
  State<NearbyTransferDialog> createState() => _NearbyTransferDialogState();
}

class _NearbyTransferDialogState extends State<NearbyTransferDialog>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  _NearbyUiPhase _phase = _NearbyUiPhase.checking;
  NearbyEnvironmentStatus? _envStatus;
  StreamSubscription<NearbyEvent>? _sub;
  Timer? _scanTimer;
  late final AnimationController _radarController;
  late final ScrollController _scrollController;

  final List<NearbyEndpoint> _discovered = [];
  String? _pendingEndpointId;
  String? _pendingEndpointName;
  String? _authDigits;
  bool _acceptedLocally = false;
  NearbyTransferOffer? _incomingOffer;
  double? _progress;
  int _bytesTransferred = 0;
  int _totalBytes = 0;
  NearbyErrorInfo? _errorInfo;
  bool _autoExplainPermissions = false;
  bool _reduceMotion = false;
  bool _isRescanning = false;
  int _scanEpoch = 0;

  NearbySharingStrings get _s => NearbySharingStrings(widget.language);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _scrollController = ScrollController();
    _initAndStart();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncAnimation();
  }

  @override
  void dispose() {
    _scanEpoch++;
    WidgetsBinding.instance.removeObserver(this);
    _scanTimer?.cancel();
    _radarController.dispose();
    _scrollController.dispose();
    _sub?.cancel();
    unawaited(NearbySharingService.stopAll());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_phase == _NearbyUiPhase.needsSetup ||
            _phase == _NearbyUiPhase.error)) {
      _refreshReadinessAndAutoContinue();
    }
  }

  void _syncAnimation() {
    final active = (_phase == _NearbyUiPhase.discovering ||
            _phase == _NearbyUiPhase.advertising) &&
        !_reduceMotion;
    if (active) {
      if (!_radarController.isAnimating) {
        _radarController.repeat();
      }
    } else {
      if (_radarController.isAnimating) {
        _radarController.stop();
      }
    }
  }

  Future<void> _refreshReadinessAndAutoContinue() async {
    try {
      final status = await NearbySharingService.checkEnvironment();
      if (!mounted) return;
      setState(() => _envStatus = status);
      if (status.isReady) {
        await _startRoleOperation(status);
      }
    } catch (_) {}
  }

  Future<void> _initAndStart({bool preserveDiscoveringUi = false}) async {
    if (preserveDiscoveringUi && _isRescanning) return;
    final epoch = ++_scanEpoch;
    _scanTimer?.cancel();
    setState(() {
      if (preserveDiscoveringUi) {
        _isRescanning = true;
        _phase = _NearbyUiPhase.discovering;
      } else {
        _isRescanning = false;
        _phase = _NearbyUiPhase.checking;
      }
      _errorInfo = null;
      _discovered.clear();
      _pendingEndpointId = null;
      _pendingEndpointName = null;
      _authDigits = null;
      _acceptedLocally = false;
      _incomingOffer = null;
      _progress = null;
      _bytesTransferred = 0;
      _totalBytes = 0;
    });
    _syncAnimation();

    try {
      final status = await NearbySharingService.checkEnvironment();
      if (!mounted || epoch != _scanEpoch) return;
      _envStatus = status;

      if (!status.isHardwareSupported) {
        setState(() {
          _errorInfo = NearbyErrorInfo(
            kind: NearbyErrorKind.gmsUnavailable,
            title: 'Nearby sharing unavailable',
            message: !status.hasGms
                ? 'Google Play Services is required for direct nearby sharing. You can still share a file using available sharing apps.'
                : 'Required Bluetooth or Wi-Fi hardware is not available on this device.',
            primaryAction: widget.isSender
                ? NearbyRecoveryAction.shareAsFile
                : NearbyRecoveryAction.done,
            secondaryAction: NearbyRecoveryAction.cancel,
          );
          _phase = _NearbyUiPhase.error;
        });
        _syncAnimation();
        return;
      }

      if (!status.isReady) {
        setState(() {
          _phase = _NearbyUiPhase.needsSetup;
        });
        _syncAnimation();
        return;
      }

      await _startRoleOperation(status, epoch: epoch);
    } on Exception catch (e) {
      if (!mounted || epoch != _scanEpoch) return;
      _showMappedError(
        e is NearbyException
            ? e.info
            : NearbyErrorMapper.fromEvent('UNKNOWN'),
      );
    } finally {
      if (mounted && epoch == _scanEpoch && _isRescanning) {
        setState(() => _isRescanning = false);
      }
    }
  }

  Future<void> _startRoleOperation(
    NearbyEnvironmentStatus status, {
    int? epoch,
  }) async {
    final activeEpoch = epoch ?? _scanEpoch;
    final oldSub = _sub;
    _sub = null;
    unawaited(oldSub?.cancel());
    final stream = NearbyTransferDialog.eventsOverride ?? NearbySharingService.events;
    _sub = stream.listen(_handleNearbyEvent);

    try {
      if (widget.isSender) {
        _discovered.clear();
        setState(() {
          _phase = _NearbyUiPhase.discovering;
        });
        _syncAnimation();
        _startScanTimeout();
        await NearbySharingService.startDiscovery();
      } else {
        setState(() {
          _phase = _NearbyUiPhase.advertising;
        });
        _syncAnimation();
        await NearbySharingService.startAdvertising(
          deviceName: status.sessionDeviceName,
        );
      }
    } catch (e) {
      if (!mounted || activeEpoch != _scanEpoch) return;
      final info = e is NearbyException
          ? e.info
          : NearbyErrorMapper.fromEvent('UNKNOWN');
      _showMappedError(info);
    }
  }

  void _startScanTimeout() {
    _scanTimer?.cancel();
    _scanTimer = Timer(NearbyTransferDialog.scanTimeout, () {
      if (!mounted) return;
      if (_phase == _NearbyUiPhase.discovering && _discovered.isEmpty) {
        unawaited(NearbySharingService.stopAll());
        setState(() {
          _phase = _NearbyUiPhase.empty;
        });
        _syncAnimation();
      }
    });
  }

  void _showMappedError(NearbyErrorInfo info) {
    _scanTimer?.cancel();
    unawaited(NearbySharingService.stopAll());
    setState(() {
      _errorInfo = info;
      _phase = _NearbyUiPhase.error;
    });
    _syncAnimation();
  }

  void _handleNearbyEvent(NearbyEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case 'endpointFound':
        final id = event.data['endpointId']?.toString() ?? '';
        final name = event.data['endpointName']?.toString() ?? 'Simple AAC Device';
        if (id.isNotEmpty && !_discovered.any((e) => e.endpointId == id)) {
          _scanTimer?.cancel();
          setState(() {
            _discovered.add(NearbyEndpoint(endpointId: id, endpointName: name));
          });
        }
        break;
      case 'endpointLost':
        final id = event.data['endpointId']?.toString() ?? '';
        setState(() {
          _discovered.removeWhere((e) => e.endpointId == id);
        });
        break;
      case 'connectionInitiated':
        _scanTimer?.cancel();
        setState(() {
          _pendingEndpointId = event.data['endpointId']?.toString();
          _pendingEndpointName =
              event.data['endpointName']?.toString() ?? 'Simple AAC Device';
          _authDigits = event.data['authDigits']?.toString() ?? '----';
          _acceptedLocally = false;
          _phase = _NearbyUiPhase.confirmCode;
        });
        _syncAnimation();
        break;
      case 'connected':
        setState(() {
          _incomingOffer = null;
          _progress = null;
          _bytesTransferred = 0;
          _totalBytes = widget.offer?.sizeBytes ?? 0;
          _phase = widget.isSender && widget.offer != null
              ? _NearbyUiPhase.awaitingOfferConsent
              : _NearbyUiPhase.transferring;
        });
        _syncAnimation();
        break;
      case 'transferOffer':
        final offer = NearbyTransferOffer.fromEvent(event.data);
        setState(() {
          _incomingOffer = offer;
          _totalBytes = offer.sizeBytes;
          _phase = _NearbyUiPhase.awaitingOfferConsent;
        });
        _syncAnimation();
        break;
      case 'offerAccepted':
        setState(() {
          _phase = _NearbyUiPhase.transferring;
        });
        _syncAnimation();
        break;
      case 'transferDeclined':
        _showMappedError(NearbyErrorMapper.fromEvent('TRANSFER_DECLINED'));
        break;
      case 'connectionFailed':
      case 'connectionRejected':
        final code = event.data['code']?.toString();
        final statusCode = (event.data['statusCode'] as num?)?.toInt();
        _showMappedError(
          NearbyErrorMapper.fromEvent(code ?? 'CONNECTION_REJECTED',
              statusCode: statusCode),
        );
        break;
      case 'transferProgress':
        final transferred = (event.data['bytesTransferred'] as num?)?.toInt() ?? 0;
        final total = (event.data['totalBytes'] as num?)?.toInt() ?? 0;
        setState(() {
          _phase = _NearbyUiPhase.transferring;
          _bytesTransferred = transferred;
          _totalBytes = total;
          _progress = total > 0 ? (transferred / total).clamp(0.0, 1.0) : null;
        });
        break;
      case 'sendCompleted':
        setState(() {
          _progress = 1.0;
          _phase = _NearbyUiPhase.completed;
        });
        _syncAnimation();
        break;
      case 'fileReceived':
        final path = event.data['filePath']?.toString();
        if (path != null && path.isNotEmpty) {
          Navigator.of(context).pop(File(path));
        } else {
          _showMappedError(NearbyErrorMapper.fromEvent('INVALID_RECEIVED_FILE'));
        }
        break;
      case 'transferFailed':
        final status = event.data['status']?.toString() ?? 'failure';
        _showMappedError(
          NearbyErrorMapper.fromEvent(
            status == 'canceled' ? 'CANCELED' : 'TRANSFER_INTERRUPTED',
          ),
        );
        break;
      case 'disconnected':
        if (_phase != _NearbyUiPhase.completed &&
            _phase != _NearbyUiPhase.error) {
          _showMappedError(NearbyErrorMapper.fromEvent('DISCONNECTED'));
        }
        break;
      case 'error':
        final code = event.data['code']?.toString();
        final statusCode = (event.data['statusCode'] as num?)?.toInt();
        _showMappedError(NearbyErrorMapper.fromEvent(code, statusCode: statusCode));
        break;
    }
  }

  Future<void> _selectReceiver(NearbyEndpoint endpoint) async {
    final filePath = widget.filePathToSend;
    if (filePath == null) return;
    _scanTimer?.cancel();
    setState(() {
      _pendingEndpointId = endpoint.endpointId;
      _pendingEndpointName = endpoint.endpointName;
      _phase = _NearbyUiPhase.connecting;
    });
    _syncAnimation();
    try {
      await NearbySharingService.connectToEndpoint(
        endpointId: endpoint.endpointId,
        filePath: filePath,
        senderName: _envStatus?.sessionDeviceName,
        offer: widget.offer,
      );
    } catch (e) {
      if (!mounted) return;
      _showMappedError(NearbyErrorMapper.fromEvent('CONNECTION_FAILED'));
    }
  }

  Future<void> _acceptCode() async {
    final id = _pendingEndpointId;
    if (id == null || _acceptedLocally) return;
    setState(() => _acceptedLocally = true);
    try {
      await NearbySharingService.acceptConnection(id);
    } catch (_) {
      if (!mounted) return;
      _showMappedError(NearbyErrorMapper.fromEvent('CONNECTION_FAILED'));
    }
  }

  Future<void> _rejectCode() async {
    final id = _pendingEndpointId;
    if (id != null) {
      await NearbySharingService.rejectConnection(id);
    } else {
      await NearbySharingService.stopAll();
    }
    if (mounted) {
      Navigator.of(context).pop(widget.isSender ? false : null);
    }
  }

  Future<void> _respondToOffer(bool accept) async {
    final id = _pendingEndpointId;
    if (id == null) return;
    if (accept) {
      setState(() => _phase = _NearbyUiPhase.transferring);
    }
    try {
      await NearbySharingService.respondToOffer(endpointId: id, accept: accept);
      if (!accept && mounted) {
        Navigator.of(context).pop(null);
      }
    } catch (_) {
      if (mounted) {
        _showMappedError(NearbyErrorMapper.fromEvent('TRANSFER_INTERRUPTED'));
      }
    }
  }

  Future<void> _handlePermissionTap() async {
    final status = _envStatus;
    if (status != null &&
        status.permissionState == NearbyPermissionState.permanentlyDenied) {
      await NearbySharingService.openAppSettings();
      return;
    }
    if (!_autoExplainPermissions) {
      setState(() => _autoExplainPermissions = true);
    }
    final granted = await NearbySharingService.requestPermissions();
    if (!mounted) return;
    await _refreshReadinessAndAutoContinue();
    if (!granted && mounted && _envStatus?.hasPermissions == false) {
      setState(() => _phase = _NearbyUiPhase.needsSetup);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _cancelAndClose() async {
    _scanEpoch++;
    _isRescanning = false;
    _scanTimer?.cancel();
    await NearbySharingService.cancelTransfer();
    if (mounted) {
      Navigator.of(context).pop(widget.isSender ? false : null);
    }
  }

  void _triggerFallbackShare() {
    Navigator.of(context).pop(widget.isSender ? false : null);
    widget.onFallbackShareAsFile?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopHeader(colorScheme),
              const SizedBox(height: 12),
              Flexible(
                child: DialogScrollbar(
                  controller: _scrollController,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: _buildPhaseBody(colorScheme),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildFooterActions(colorScheme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(ColorScheme colorScheme) {
    final headerTitle = switch (_phase) {
      _NearbyUiPhase.needsSetup => _s.setupTitle,
      _NearbyUiPhase.discovering => _s.devicesNearbyTitle,
      _NearbyUiPhase.empty => _s.noDevicesFoundTitle,
      _NearbyUiPhase.advertising => _s.readyToReceiveTitle,
      _NearbyUiPhase.confirmCode => _s.doCodesMatchTitle,
      _NearbyUiPhase.awaitingOfferConsent =>
        widget.isSender ? _s.transferTitle : _s.acceptContentTitle,
      _NearbyUiPhase.transferring =>
        widget.isSender ? _s.transferTitle : _s.receivingTitle,
      _NearbyUiPhase.completed => _s.sentSuccessfullyTitle,
      _NearbyUiPhase.error => _errorInfo?.title ?? 'Sharing error',
      _NearbyUiPhase.checking || _NearbyUiPhase.connecting =>
        widget.isSender ? _s.shareNearbyTitle : _s.receiveNearbyTitle,
    };

    final eyebrow = switch (_phase) {
      _NearbyUiPhase.needsSetup => _s.setupStepEyebrow,
      _NearbyUiPhase.discovering => _s.findDevicesEyebrow,
      _NearbyUiPhase.confirmCode => _s.verifyEyebrow,
      _ => widget.isSender ? _s.shareNearbyTitle : _s.receiveNearbyTitle,
    };

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: (_phase == _NearbyUiPhase.error
                    ? colorScheme.error
                    : colorScheme.primary)
                .withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _phase == _NearbyUiPhase.error
                ? Icons.warning_amber_rounded
                : Icons.wifi_tethering_rounded,
            color: _phase == _NearbyUiPhase.error
                ? colorScheme.error
                : colorScheme.primary,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                headerTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: _s.cancel,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: _cancelAndClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }

  Widget _buildPhaseBody(ColorScheme colorScheme) {
    switch (_phase) {
      case _NearbyUiPhase.checking:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('Checking device readiness...'),
            ],
          ),
        );

      case _NearbyUiPhase.needsSetup:
        return _buildSetupBody(colorScheme);

      case _NearbyUiPhase.discovering:
        return _buildDiscoveringBody(colorScheme);

      case _NearbyUiPhase.empty:
        return _buildEmptyBody(colorScheme);

      case _NearbyUiPhase.advertising:
        return _buildAdvertisingBody(colorScheme);

      case _NearbyUiPhase.connecting:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text('Connecting to ${_pendingEndpointName ?? "device"}...'),
            ],
          ),
        );

      case _NearbyUiPhase.confirmCode:
        return _buildVerifyCodeBody(colorScheme);

      case _NearbyUiPhase.awaitingOfferConsent:
        return _buildOfferConsentBody(colorScheme);

      case _NearbyUiPhase.transferring:
        return _buildTransferringBody(colorScheme);

      case _NearbyUiPhase.completed:
        return _buildCompletedBody(colorScheme);

      case _NearbyUiPhase.error:
        return _buildErrorBody(colorScheme);
    }
  }

  Widget _buildSetupBody(ColorScheme colorScheme) {
    final st = _envStatus!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _s.setupSubtitle,
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        _ReadinessRow(
          icon: Icons.bluetooth_rounded,
          title: _s.bluetoothLabel,
          isReady: st.isBluetoothEnabled,
          statusText: st.isBluetoothEnabled ? _s.readyLabel : _s.actionNeeded,
          actionLabel: st.isBluetoothEnabled ? null : _s.turnOnLabel,
          onAction: st.isBluetoothEnabled
              ? null
              : () async {
                  await NearbySharingService.requestEnableBluetooth();
                  await _refreshReadinessAndAutoContinue();
                },
        ),
        const SizedBox(height: 8),
        _ReadinessRow(
          icon: Icons.wifi_rounded,
          title: _s.wifiLabel,
          isReady: st.isWifiEnabled,
          statusText: st.isWifiEnabled ? _s.readyLabel : _s.actionNeeded,
          actionLabel: st.isWifiEnabled ? null : _s.enableLabel,
          onAction: st.isWifiEnabled
              ? null
              : () => NearbySharingService.openWifiSettings(),
        ),
        if (st.isLocationRequired) ...[
          const SizedBox(height: 8),
          _ReadinessRow(
            icon: Icons.location_on_outlined,
            title: _s.locationLabel,
            isReady: st.isLocationEnabled,
            statusText:
                st.isLocationEnabled ? _s.readyLabel : _s.requiredOnThisPhone,
            actionLabel: st.isLocationEnabled ? null : _s.enableLabel,
            onAction: st.isLocationEnabled
                ? null
                : () => NearbySharingService.openLocationSettings(),
          ),
        ],
        const SizedBox(height: 8),
        _ReadinessRow(
          icon: Icons.verified_user_outlined,
          title: _s.permissionsLabel,
          isReady: st.hasPermissions,
          statusText: st.hasPermissions
              ? _s.allowedLabel
              : (st.permissionState == NearbyPermissionState.permanentlyDenied
                  ? 'Disabled in Settings'
                  : _s.actionNeeded),
          actionLabel: st.hasPermissions
              ? null
              : (st.permissionState == NearbyPermissionState.permanentlyDenied
                  ? _s.openSettingsLabel
                  : _s.allowLabel),
          onAction: st.hasPermissions ? null : _handlePermissionTap,
        ),
        const SizedBox(height: 12),
        _InfoBanner(
          icon: Icons.info_outline_rounded,
          text: _autoExplainPermissions
              ? 'Simple AAC needs nearby device permission to find and connect to the other caregiver phone offline. It does not track your location.'
              : _s.setupFooterNote,
        ),
      ],
    );
  }

  Widget _buildDiscoveringBody(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _s.devicesNearbySubtitle,
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Center(
          child: SizedBox(
            width: 112,
            height: 112,
            child: CustomPaint(
              painter: _RadarPulsePainter(
                animation: _radarController,
                color: colorScheme.primary,
              ),
              child: Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.smartphone_rounded,
                    color: colorScheme.primary,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _s.availableReceivers,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_discovered.length} found',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_discovered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Scanning nearby...',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          )
        else
          ..._discovered.map(
            (ep) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _selectReceiver(ep),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Icon(Icons.phone_android_rounded,
                              color: colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ep.endpointName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _s.readyToReceiveSubtitle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: colorScheme.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        const _InfoBanner(
          icon: Icons.verified_user_outlined,
          text:
              'Match the name on the receiving phone. You will confirm a security code on both devices.',
        ),
      ],
    );
  }

  Widget _buildEmptyBody(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _s.noDevicesFoundSubtitle,
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'On the other phone',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 6),
              Text(
                'Open Simple AAC → Settings → Receive Nearby. Keep it open and complete any required setup.',
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const _InfoBanner(
          icon: Icons.info_outline_rounded,
          text:
              'Keep both phones close. Make sure Bluetooth and Wi-Fi are on. Older Android phones also require Location.',
        ),
      ],
    );
  }

  Widget _buildAdvertisingBody(ColorScheme colorScheme) {
    final visibleName = _envStatus?.sessionDeviceName ?? 'Simple AAC Device';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _s.readyToReceiveHint,
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Center(
          child: SizedBox(
            width: 112,
            height: 112,
            child: CustomPaint(
              painter: _RadarPulsePainter(
                animation: _radarController,
                color: colorScheme.primary,
              ),
              child: Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.smartphone_rounded,
                    color: colorScheme.primary,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                _s.yourVisibleName,
                style: TextStyle(
                  fontSize: 12.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                visibleName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _s.waitingForSender,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _InfoBanner(
          icon: Icons.verified_user_outlined,
          text:
              'Tell the sender this name. You will confirm a matching security code before accepting anything.',
        ),
      ],
    );
  }

  Widget _buildVerifyCodeBody(ColorScheme colorScheme) {
    final digits = (_authDigits ?? '----').split('');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _s.doCodesMatchSubtitle,
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            _pendingEndpointName ?? 'Simple AAC Device',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: digits
              .map(
                (ch) => Container(
                  width: 48,
                  height: 58,
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    ch,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        if (_acceptedLocally)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _s.waitingForPeerCode,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ),
        const _InfoBanner(
          icon: Icons.shield_outlined,
          text:
              'If the codes are different, reject the connection. Never accept an unknown device.',
        ),
      ],
    );
  }

  Widget _buildOfferConsentBody(ColorScheme colorScheme) {
    if (widget.isSender) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(
              _s.waitingForReceiverConsent,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final offer = _incomingOffer!;
    final isBackup = offer.packageType == 'backup';
    final countText = isBackup
        ? 'Full backup • ${_formatBytes(offer.sizeBytes)}'
        : '${offer.cardCount} card(s)'
            '${offer.folderCount > 0 ? " • ${offer.folderCount} folder(s)" : ""}'
            ' • ${_formatBytes(offer.sizeBytes)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'A connected device wants to share content with you.',
          style: TextStyle(fontSize: 13.5, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                isBackup ? Icons.backup_rounded : Icons.folder_copy_rounded,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countText,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _InfoBanner(
          icon: Icons.verified_outlined,
          text: isBackup
              ? 'Receiving does not replace your board yet. You will review the backup warning before restoring.'
              : 'Receiving does not add cards yet. You can review the content and choose where it goes.',
        ),
      ],
    );
  }

  Widget _buildTransferringBody(ColorScheme colorScheme) {
    final pct = _progress != null ? (_progress! * 100).round() : null;
    final label = widget.isSender ? widget.subtitle : (_incomingOffer?.title ?? 'Shared Package');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              if (pct != null)
                Text(
                  '$pct%',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _progress, minHeight: 8),
              const SizedBox(height: 8),
              if (_totalBytes > 0)
                Text(
                  '${_formatBytes(_bytesTransferred)} of ${_formatBytes(_totalBytes)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Connected: ${_pendingEndpointName ?? "Simple AAC Device"}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildCompletedBody(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              color: colorScheme.primary,
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _s.sentSuccessfullySubtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 14),
        _InfoBanner(
          icon: Icons.info_outline_rounded,
          text: _s.sentNotImportedNote,
        ),
      ],
    );
  }

  Widget _buildErrorBody(ColorScheme colorScheme) {
    final err = _errorInfo!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          err.message,
          style: TextStyle(fontSize: 14, color: colorScheme.onSurfaceVariant),
        ),
        if (err.tips.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Try these checks',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(height: 6),
                ...err.tips.map(
                  (tip) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline_rounded,
                            size: 16, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(tip, style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFooterActions(ColorScheme colorScheme) {
    switch (_phase) {
      case _NearbyUiPhase.needsSetup:
        final ready = _envStatus?.isReady == true;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: ready
                  ? () => _startRoleOperation(_envStatus!)
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_s.continueLabel),
            ),
            if (widget.isSender && widget.onFallbackShareAsFile != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _triggerFallbackShare,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.useFileSharingInstead),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: _cancelAndClose,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text(_s.cancel),
            ),
          ],
        );

      case _NearbyUiPhase.discovering:
      case _NearbyUiPhase.empty:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: _isRescanning
                  ? null
                  : () => _initAndStart(preserveDiscoveringUi: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(_s.scanAgain),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            if (_phase == _NearbyUiPhase.empty) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  setState(() => _phase = _NearbyUiPhase.needsSetup);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.checkSettings),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: _cancelAndClose,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text(_s.cancel),
            ),
          ],
        );

      case _NearbyUiPhase.advertising:
        return OutlinedButton(
          onPressed: _cancelAndClose,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(_s.stopReceiving),
        );

      case _NearbyUiPhase.confirmCode:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _acceptedLocally ? null : _acceptCode,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_s.codesMatch),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _rejectCode,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_s.rejectConnection),
            ),
          ],
        );

      case _NearbyUiPhase.awaitingOfferConsent:
        if (widget.isSender) {
          return OutlinedButton(
            onPressed: _cancelAndClose,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(_s.cancelTransfer),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: () => _respondToOffer(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_s.acceptAndReceive),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _respondToOffer(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_s.decline),
            ),
          ],
        );

      case _NearbyUiPhase.transferring:
      case _NearbyUiPhase.connecting:
      case _NearbyUiPhase.checking:
        return OutlinedButton(
          onPressed: _cancelAndClose,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(_s.cancelTransfer),
        );

      case _NearbyUiPhase.completed:
        return FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(_s.done),
        );

      case _NearbyUiPhase.error:
        final err = _errorInfo!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (err.primaryAction == NearbyRecoveryAction.retry)
              FilledButton(
                onPressed: _initAndStart,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.retry),
              )
            else if (err.primaryAction == NearbyRecoveryAction.checkSettings)
              FilledButton(
                onPressed: () {
                  setState(() => _phase = _NearbyUiPhase.needsSetup);
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.checkSettings),
              )
            else if (err.primaryAction == NearbyRecoveryAction.openStorageSettings)
              FilledButton(
                onPressed: () => NearbySharingService.openStorageSettings(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Open storage settings'),
              )
            else if (err.primaryAction == NearbyRecoveryAction.shareAsFile &&
                widget.onFallbackShareAsFile != null)
              FilledButton(
                onPressed: _triggerFallbackShare,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.useFileSharingInstead),
              )
            else
              FilledButton(
                onPressed: _cancelAndClose,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.done),
              ),
            if (err.secondaryAction == NearbyRecoveryAction.checkSettings) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  setState(() => _phase = _NearbyUiPhase.needsSetup);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.checkSettings),
              ),
            ] else if (err.secondaryAction == NearbyRecoveryAction.shareAsFile &&
                widget.onFallbackShareAsFile != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _triggerFallbackShare,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_s.useFileSharingInstead),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: _cancelAndClose,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text(_s.cancel),
            ),
          ],
        );
    }
  }
}

class NearbyException implements Exception {
  final NearbyErrorInfo info;
  const NearbyException(this.info);
}

class _ReadinessRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isReady;
  final String statusText;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _ReadinessRow({
    required this.icon,
    required this.title,
    required this.isReady,
    required this.statusText,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: isReady ? colorScheme.primary : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isReady
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (isReady)
            Icon(Icons.check_circle_rounded,
                color: colorScheme.primary, size: 22)
          else if (actionLabel != null && onAction != null)
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(76, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoBanner({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarPulsePainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;

  _RadarPulsePainter({required this.animation, required this.color})
      : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2;
    final t = animation.value;

    for (var i = 0; i < 3; i++) {
      final phase = (t + i / 3.0) % 1.0;
      final radius = 24.0 + (maxRadius - 24.0) * phase;
      final alpha = (1.0 - phase) * 0.28;
      final paint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPulsePainter oldDelegate) =>
      oldDelegate.color != color;
}
