import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../services/nearby_sharing_service.dart';
import 'styled_dialog_header.dart';

enum _NearbyUiPhase {
  checking,
  needsSetup,
  discoveringOrAdvertising,
  confirmCode,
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

  const NearbyTransferDialog({
    Key? key,
    required this.isSender,
    this.filePathToSend,
    required this.title,
    required this.subtitle,
  }) : super(key: key);

  static Future<bool?> showSend(
    BuildContext context, {
    required String filePath,
    required String title,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NearbyTransferDialog(
        isSender: true,
        filePathToSend: filePath,
        title: 'Share Nearby',
        subtitle: title,
      ),
    );
  }

  static Future<File?> showReceive(BuildContext context) {
    return showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const NearbyTransferDialog(
        isSender: false,
        title: 'Receive Nearby',
        subtitle: 'Accept a direct transfer from another Simple AAC device',
      ),
    );
  }

  @override
  State<NearbyTransferDialog> createState() => _NearbyTransferDialogState();
}

class _NearbyTransferDialogState extends State<NearbyTransferDialog> {
  _NearbyUiPhase _phase = _NearbyUiPhase.checking;
  NearbyEnvironmentStatus? _envStatus;
  StreamSubscription<NearbyEvent>? _sub;

  final List<NearbyEndpoint> _discovered = [];
  String? _pendingEndpointId;
  String? _pendingEndpointName;
  String? _authDigits;
  bool _acceptedLocally = false;
  double? _progress;
  String _statusMessage = 'Checking device readiness...';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initAndStart();
  }

  @override
  void dispose() {
    _sub?.cancel();
    unawaited(NearbySharingService.stopAll());
    super.dispose();
  }

  Future<void> _initAndStart() async {
    setState(() {
      _phase = _NearbyUiPhase.checking;
      _errorMessage = null;
    });

    try {
      final status = await NearbySharingService.checkEnvironment();
      if (!mounted) return;
      _envStatus = status;

      if (!status.hasGms) {
        setState(() {
          _phase = _NearbyUiPhase.error;
          _errorMessage =
              'Google Play Services is required for direct Nearby sharing. Please use Share or Save as File instead.';
        });
        return;
      }

      if (!status.isReady) {
        setState(() => _phase = _NearbyUiPhase.needsSetup);
        return;
      }

      _sub?.cancel();
      _sub = NearbySharingService.events.listen(_handleNearbyEvent);

      if (widget.isSender) {
        await NearbySharingService.startDiscovery();
        if (!mounted) return;
        setState(() {
          _phase = _NearbyUiPhase.discoveringOrAdvertising;
          _statusMessage = 'Looking for nearby Simple AAC devices...';
        });
      } else {
        await NearbySharingService.startAdvertising();
        if (!mounted) return;
        setState(() {
          _phase = _NearbyUiPhase.discoveringOrAdvertising;
          _statusMessage =
              'Ready to receive. Ask the sender to select "Simple AAC Device".';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _NearbyUiPhase.error;
        _errorMessage = 'Could not start Nearby sharing: $e';
      });
    }
  }

  void _handleNearbyEvent(NearbyEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case 'endpointFound':
        final id = event.data['endpointId']?.toString() ?? '';
        final name = event.data['endpointName']?.toString() ?? 'Simple AAC Device';
        if (id.isNotEmpty && !_discovered.any((e) => e.endpointId == id)) {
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
        setState(() {
          _pendingEndpointId = event.data['endpointId']?.toString();
          _pendingEndpointName =
              event.data['endpointName']?.toString() ?? 'Simple AAC Device';
          _authDigits = event.data['authDigits']?.toString() ?? '----';
          _acceptedLocally = false;
          _phase = _NearbyUiPhase.confirmCode;
        });
        break;
      case 'connected':
        setState(() {
          _phase = _NearbyUiPhase.transferring;
          _progress = null;
          _statusMessage = widget.isSender
              ? 'Sending package directly...'
              : 'Receiving package...';
        });
        break;
      case 'transferProgress':
        final transferred =
            (event.data['bytesTransferred'] as num?)?.toDouble() ?? 0;
        final total = (event.data['totalBytes'] as num?)?.toDouble() ?? 0;
        setState(() {
          _progress = total > 0 ? (transferred / total).clamp(0.0, 1.0) : null;
        });
        break;
      case 'sendCompleted':
        setState(() {
          _phase = _NearbyUiPhase.completed;
          _progress = 1.0;
          _statusMessage = 'Sent! Waiting for receiver to review and import.';
        });
        break;
      case 'fileReceived':
        final filePath = event.data['filePath']?.toString();
        if (filePath != null && filePath.isNotEmpty) {
          Navigator.of(context).pop(File(filePath));
        }
        break;
      case 'connectionRejected':
      case 'transferFailed':
      case 'error':
      case 'disconnected':
        if (_phase != _NearbyUiPhase.completed) {
          setState(() {
            _phase = _NearbyUiPhase.error;
            _errorMessage = event.data['message']?.toString() ??
                'Transfer was cancelled or disconnected.';
          });
        }
        break;
    }
  }

  Future<void> _grantPermissions() async {
    final granted = await NearbySharingService.requestPermissions();
    if (!mounted) return;
    if (granted) {
      await _initAndStart();
    } else {
      setState(() {
        _phase = _NearbyUiPhase.error;
        _errorMessage =
            'Nearby permissions are required to discover and connect to nearby devices.';
      });
    }
  }

  Future<void> _selectReceiver(NearbyEndpoint ep) async {
    final path = widget.filePathToSend;
    if (path == null) return;
    setState(() {
      _statusMessage = 'Connecting to ${ep.endpointName}...';
    });
    try {
      await NearbySharingService.connectToEndpoint(
        endpointId: ep.endpointId,
        filePath: path,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _NearbyUiPhase.error;
        _errorMessage = 'Connection failed: $e';
      });
    }
  }

  Future<void> _confirmConnection() async {
    final id = _pendingEndpointId;
    if (id == null) return;
    setState(() => _acceptedLocally = true);
    try {
      await NearbySharingService.acceptConnection(id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _NearbyUiPhase.error;
        _errorMessage = 'Could not accept connection: $e';
      });
    }
  }

  Future<void> _cancelAndClose() async {
    await NearbySharingService.cancelTransfer();
    if (mounted) {
      Navigator.of(context).pop(widget.isSender ? false : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: StyledDialogHeader(
        icon: Icons.wifi_tethering_rounded,
        title: widget.title,
        subtitle: widget.subtitle,
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: _buildBody(colorScheme),
        ),
      ),
      actions: [
        if (_phase == _NearbyUiPhase.completed)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Done'),
          )
        else
          TextButton(
            key: const ValueKey('nearby_cancel_btn'),
            onPressed: _cancelAndClose,
            child: const Text('Cancel'),
          ),
      ],
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    switch (_phase) {
      case _NearbyUiPhase.checking:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(_statusMessage),
            ],
          ),
        );
      case _NearbyUiPhase.needsSetup:
        final s = _envStatus!;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!s.isBluetoothEnabled || !s.isWifiEnabled)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Please turn ON both Bluetooth and Wi-Fi in your phone settings (no internet or router connection is needed), then tap Retry.',
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            if (!s.hasPermissions)
              FilledButton.icon(
                icon: const Icon(Icons.security_rounded, size: 18),
                label: const Text('Allow Nearby Permissions'),
                onPressed: _grantPermissions,
              )
            else
              FilledButton.icon(
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry Check'),
                onPressed: _initAndStart,
              ),
          ],
        );
      case _NearbyUiPhase.discoveringOrAdvertising:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(_statusMessage)),
              ],
            ),
            if (widget.isSender) ...[
              const SizedBox(height: 14),
              if (_discovered.isEmpty)
                Text(
                  'Make sure the other phone has "Receive Nearby" open.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              else
                ..._discovered.map(
                  (ep) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.phone_android_rounded),
                      title: Text(ep.endpointName),
                      subtitle: const Text('Tap to connect'),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                      onTap: () => _selectReceiver(ep),
                    ),
                  ),
                ),
            ],
          ],
        );
      case _NearbyUiPhase.confirmCode:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Confirm this code matches on ${_pendingEndpointName ?? "the other device"}:',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _authDigits ?? '----',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 6,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_acceptedLocally)
              const Center(child: Text('Waiting for the other device to confirm...'))
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () async {
                      if (_pendingEndpointId != null) {
                        await NearbySharingService.rejectConnection(_pendingEndpointId!);
                      }
                      if (mounted) Navigator.of(context).pop(widget.isSender ? false : null);
                    },
                    child: const Text('Reject'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('nearby_accept_code_btn'),
                    onPressed: _confirmConnection,
                    child: Text(widget.isSender ? 'Confirm & Send' : 'Accept'),
                  ),
                ],
              ),
          ],
        );
      case _NearbyUiPhase.transferring:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_statusMessage),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            if (_progress != null)
              Text(
                '${(_progress! * 100).round()}%',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12.5),
              ),
          ],
        );
      case _NearbyUiPhase.completed:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.green, size: 48),
            const SizedBox(height: 10),
            Text(_statusMessage, textAlign: TextAlign.center),
          ],
        );
      case _NearbyUiPhase.error:
        return Text(
          _errorMessage ?? 'Nearby sharing failed.',
          style: TextStyle(color: colorScheme.error),
        );
    }
  }
}
