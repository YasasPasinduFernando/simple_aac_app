import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum NearbyPermissionState {
  notRequested,
  granted,
  denied,
  permanentlyDenied,
}

class NearbyEnvironmentStatus {
  final bool hasGms;
  final bool hasBluetoothHardware;
  final bool isBluetoothEnabled;
  final bool hasWifiHardware;
  final bool isWifiEnabled;
  final bool isLocationRequired;
  final bool isLocationEnabled;
  final bool hasPermissions;
  final List<String> missingPermissions;
  final NearbyPermissionState permissionState;
  final int availableStorageBytes;
  final int sdkInt;
  final String sessionDeviceName;

  const NearbyEnvironmentStatus({
    required this.hasGms,
    this.hasBluetoothHardware = true,
    required this.isBluetoothEnabled,
    this.hasWifiHardware = true,
    required this.isWifiEnabled,
    this.isLocationRequired = false,
    this.isLocationEnabled = true,
    required this.hasPermissions,
    required this.missingPermissions,
    this.permissionState = NearbyPermissionState.notRequested,
    this.availableStorageBytes = -1,
    required this.sdkInt,
    this.sessionDeviceName = 'Simple AAC Device',
  });

  bool get isHardwareSupported =>
      hasGms && hasBluetoothHardware && hasWifiHardware;

  bool get isReady =>
      hasGms &&
      hasBluetoothHardware &&
      isBluetoothEnabled &&
      hasWifiHardware &&
      isWifiEnabled &&
      (!isLocationRequired || isLocationEnabled) &&
      hasPermissions;

  factory NearbyEnvironmentStatus.fromMap(Map<dynamic, dynamic> map) {
    final missing = (map['missingPermissions'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final hasPerms = map['hasPermissions'] as bool? ?? false;
    final permStateRaw = map['permissionState']?.toString();
    final permState = switch (permStateRaw) {
      'granted' => NearbyPermissionState.granted,
      'denied' => NearbyPermissionState.denied,
      'permanentlyDenied' => NearbyPermissionState.permanentlyDenied,
      _ => hasPerms
          ? NearbyPermissionState.granted
          : NearbyPermissionState.notRequested,
    };

    return NearbyEnvironmentStatus(
      hasGms: map['hasGms'] as bool? ?? false,
      hasBluetoothHardware: map['hasBluetoothHardware'] as bool? ?? true,
      isBluetoothEnabled: map['isBluetoothEnabled'] as bool? ?? false,
      hasWifiHardware: map['hasWifiHardware'] as bool? ?? true,
      isWifiEnabled: map['isWifiEnabled'] as bool? ?? false,
      isLocationRequired: map['isLocationRequired'] as bool? ?? false,
      isLocationEnabled: map['isLocationEnabled'] as bool? ?? true,
      hasPermissions: hasPerms,
      missingPermissions: missing,
      permissionState: permState,
      availableStorageBytes:
          (map['availableStorageBytes'] as num?)?.toInt() ?? -1,
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      sessionDeviceName:
          map['sessionDeviceName']?.toString().trim().isNotEmpty == true
              ? map['sessionDeviceName'].toString().trim()
              : 'Simple AAC Device',
    );
  }
}

class NearbyEndpoint {
  final String endpointId;
  final String endpointName;

  const NearbyEndpoint({
    required this.endpointId,
    required this.endpointName,
  });
}

class NearbyTransferOffer {
  final String endpointId;
  final String title;
  final String packageType; // 'card', 'folder', or 'backup'
  final int cardCount;
  final int folderCount;
  final int mediaCount;
  final int sizeBytes;
  final int formatVersion;

  const NearbyTransferOffer({
    required this.endpointId,
    required this.title,
    required this.packageType,
    required this.cardCount,
    required this.folderCount,
    required this.mediaCount,
    required this.sizeBytes,
    required this.formatVersion,
  });

  String toOfferJson() => jsonEncode({
        'kind': 'offer',
        'title': title,
        'packageType': packageType,
        'cardCount': cardCount,
        'folderCount': folderCount,
        'mediaCount': mediaCount,
        'sizeBytes': sizeBytes,
        'formatVersion': formatVersion,
      });

  factory NearbyTransferOffer.fromEvent(Map<String, dynamic> data) {
    return NearbyTransferOffer(
      endpointId: data['endpointId']?.toString() ?? '',
      title: data['title']?.toString() ?? 'Shared Content',
      packageType: data['packageType']?.toString() ?? 'card',
      cardCount: (data['cardCount'] as num?)?.toInt() ?? 0,
      folderCount: (data['folderCount'] as num?)?.toInt() ?? 0,
      mediaCount: (data['mediaCount'] as num?)?.toInt() ?? 0,
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      formatVersion: (data['formatVersion'] as num?)?.toInt() ?? 1,
    );
  }
}

class NearbyEvent {
  final String type;
  final Map<String, dynamic> data;

  const NearbyEvent({required this.type, required this.data});
}

enum NearbyErrorKind {
  bluetoothDisabled,
  wifiDisabled,
  locationDisabled,
  missingPermission,
  permanentlyDenied,
  gmsUnavailable,
  discoveryTimeout,
  connectionRejected,
  authMismatch,
  connectionTimeout,
  radioFailure,
  staleEndpoint,
  disconnected,
  transferInterrupted,
  storageInsufficient,
  invalidPackage,
  unsupportedVersion,
  userCancelled,
  unknown,
}

enum NearbyRecoveryAction {
  retry,
  checkSettings,
  openAppSettings,
  openStorageSettings,
  shareAsFile,
  cancel,
  done,
}

class NearbyErrorInfo {
  final NearbyErrorKind kind;
  final String title;
  final String message;
  final List<String> tips;
  final NearbyRecoveryAction primaryAction;
  final NearbyRecoveryAction secondaryAction;
  final int? statusCode;

  const NearbyErrorInfo({
    required this.kind,
    required this.title,
    required this.message,
    this.tips = const [],
    required this.primaryAction,
    this.secondaryAction = NearbyRecoveryAction.cancel,
    this.statusCode,
  });
}

/// Centralized structured error mapper converting Nearby Connections SDK status codes
/// and platform errors into caregiver-friendly explanations and recovery actions.
class NearbyErrorMapper {
  static NearbyErrorInfo fromEvent(
    String? code, {
    int? statusCode,
  }) {
    if (statusCode == 8004 || code == 'CONNECTION_REJECTED') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.connectionRejected,
        title: 'Connection declined',
        message: 'The other device declined this connection.',
        tips: const [
          'Confirm both phones are ready before connecting.',
          'Start a fresh connection attempt.',
        ],
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.cancel,
        statusCode: statusCode,
      );
    }
    if (code == 'TRANSFER_DECLINED') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.connectionRejected,
        title: 'Transfer declined',
        message: 'The receiving device chose not to accept this transfer.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.cancel,
        statusCode: statusCode,
      );
    }
    if (code == 'AUTH_MISMATCH') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.authMismatch,
        title: 'Codes do not match',
        message:
            'Reject the connection and start again with the intended device.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.cancel,
        statusCode: statusCode,
      );
    }
    if (statusCode == 8007 || code == 'RADIO_ERROR') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.radioFailure,
        title: 'Unable to connect',
        message:
            'The connection could not finish. No content has been imported.',
        tips: const [
          'Check Bluetooth on both phones',
          'Check Wi-Fi on both phones',
          'Check Location if required',
        ],
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.checkSettings,
        statusCode: statusCode,
      );
    }
    if (statusCode == 8034 ||
        statusCode == 8036 ||
        code == 'MISSING_PERMISSION') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.missingPermission,
        title: 'Permission or setup needed',
        message:
            'Check that required permissions and Location Services (if required) are enabled.',
        primaryAction: NearbyRecoveryAction.checkSettings,
        secondaryAction: NearbyRecoveryAction.shareAsFile,
        statusCode: statusCode,
      );
    }
    if (statusCode == 8012 || code == 'STALE_ENDPOINT') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.staleEndpoint,
        title: 'Device no longer available',
        message:
            'The other phone is no longer ready. Scan again to find it.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.cancel,
        statusCode: statusCode,
      );
    }
    if (code == 'CONNECTION_TIMEOUT') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.connectionTimeout,
        title: 'Connection timed out',
        message:
            'Keep both phones close and make sure the other phone is ready.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.shareAsFile,
        statusCode: statusCode,
      );
    }
    if (code == 'DISCONNECTED') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.disconnected,
        title: 'Device disconnected',
        message: 'The connection ended before the transfer finished.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.shareAsFile,
        statusCode: statusCode,
      );
    }
    if (code == 'INSUFFICIENT_STORAGE') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.storageInsufficient,
        title: 'Not enough storage',
        message: 'Free some storage before receiving the content.',
        primaryAction: NearbyRecoveryAction.openStorageSettings,
        secondaryAction: NearbyRecoveryAction.cancel,
        statusCode: statusCode,
      );
    }
    if (code == 'INVALID_RECEIVED_FILE' || code == 'FILE_TOO_LARGE') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.invalidPackage,
        title: 'File could not be verified',
        message: 'Ask the sender to share the content again.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.shareAsFile,
        statusCode: statusCode,
      );
    }
    if (code == 'TRANSFER_INTERRUPTED' || code == 'TRANSFER_FAILED') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.transferInterrupted,
        title: 'Transfer incomplete',
        message: 'The transfer did not finish. Please try again.',
        primaryAction: NearbyRecoveryAction.retry,
        secondaryAction: NearbyRecoveryAction.shareAsFile,
        statusCode: statusCode,
      );
    }
    if (code == 'CANCELED') {
      return NearbyErrorInfo(
        kind: NearbyErrorKind.userCancelled,
        title: 'Sharing cancelled',
        message: 'The sharing session has ended.',
        primaryAction: NearbyRecoveryAction.done,
        secondaryAction: NearbyRecoveryAction.retry,
        statusCode: statusCode,
      );
    }
    return NearbyErrorInfo(
      kind: NearbyErrorKind.unknown,
      title: 'Sharing could not continue',
      message: 'Check your connection and try again. You can also share as a file.',
      tips: const [
        'Check Bluetooth and Wi-Fi on both phones',
        'Keep both phones close together',
      ],
      primaryAction: NearbyRecoveryAction.retry,
      secondaryAction: NearbyRecoveryAction.shareAsFile,
      statusCode: statusCode,
    );
  }

  static NearbyErrorInfo fromPlatformException(PlatformException e) {
    final details = e.details;
    final statusCode = details is Map ? (details['statusCode'] as num?)?.toInt() : null;
    if (statusCode != null) {
      return fromEvent(e.code, statusCode: statusCode);
    }
    if (e.code == 'FILE_TOO_LARGE') {
      return fromEvent('FILE_TOO_LARGE');
    }
    return fromEvent(e.code);
  }
}

/// Lightweight Android-only transport wrapper around Google Nearby Connections
/// (`Strategy.P2P_POINT_TO_POINT`) via `aac_nearby` MethodChannel/EventChannel.
class NearbySharingService {
  static const MethodChannel _channel = MethodChannel('aac_nearby');
  static const EventChannel _eventChannel = EventChannel('aac_nearby_events');

  @visibleForTesting
  static Future<NearbyEnvironmentStatus> Function()? environmentCheckOverride;

  @visibleForTesting
  static bool? isSupportedPlatformOverride;

  static bool get isSupportedPlatform =>
      isSupportedPlatformOverride ?? (!kIsWeb && Platform.isAndroid);

  static Stream<NearbyEvent> get events {
    if (!isSupportedPlatform) return const Stream.empty();
    return _eventChannel.receiveBroadcastStream().map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      final type = map['type']?.toString() ?? 'unknown';
      return NearbyEvent(type: type, data: map);
    });
  }

  static Future<NearbyEnvironmentStatus> checkEnvironment() async {
    if (environmentCheckOverride != null) {
      return environmentCheckOverride!();
    }
    if (!isSupportedPlatform) {
      return const NearbyEnvironmentStatus(
        hasGms: false,
        hasBluetoothHardware: false,
        isBluetoothEnabled: false,
        hasWifiHardware: false,
        isWifiEnabled: false,
        isLocationRequired: false,
        isLocationEnabled: true,
        hasPermissions: false,
        missingPermissions: [],
        sdkInt: 0,
      );
    }
    final raw =
        await _channel.invokeMapMethod<dynamic, dynamic>('checkEnvironment');
    return NearbyEnvironmentStatus.fromMap(raw ?? const {});
  }

  static Future<bool> requestPermissions() async {
    if (!isSupportedPlatform) return false;
    final ok = await _channel.invokeMethod<bool>('requestPermissions');
    return ok ?? false;
  }

  static Future<bool> requestEnableBluetooth() async {
    if (!isSupportedPlatform) return false;
    final ok = await _channel.invokeMethod<bool>('requestEnableBluetooth');
    return ok ?? false;
  }

  static Future<void> openWifiSettings() async {
    if (!isSupportedPlatform) return;
    await _channel.invokeMethod('openWifiSettings');
  }

  static Future<void> openLocationSettings() async {
    if (!isSupportedPlatform) return;
    await _channel.invokeMethod('openLocationSettings');
  }

  static Future<void> openAppSettings() async {
    if (!isSupportedPlatform) return;
    await _channel.invokeMethod('openAppSettings');
  }

  static Future<void> openStorageSettings() async {
    if (!isSupportedPlatform) return;
    await _channel.invokeMethod('openStorageSettings');
  }

  static Future<void> startAdvertising({String? deviceName}) async {
    await _channel.invokeMethod('startAdvertising', {
      if (deviceName != null) 'deviceName': deviceName,
    });
  }

  static Future<void> startDiscovery() async {
    await _channel.invokeMethod('startDiscovery');
  }

  static Future<void> connectToEndpoint({
    required String endpointId,
    required String filePath,
    String? senderName,
    NearbyTransferOffer? offer,
  }) async {
    await _channel.invokeMethod('connectToEndpoint', {
      'endpointId': endpointId,
      'filePath': filePath,
      if (senderName != null) 'senderName': senderName,
      if (offer != null) 'offerJson': offer.toOfferJson(),
    });
  }

  static Future<void> acceptConnection(String endpointId) async {
    await _channel.invokeMethod('acceptConnection', {'endpointId': endpointId});
  }

  static Future<void> respondToOffer({
    required String endpointId,
    required bool accept,
  }) async {
    await _channel.invokeMethod('respondToOffer', {
      'endpointId': endpointId,
      'accept': accept,
    });
  }

  static Future<void> rejectConnection(String endpointId) async {
    await _channel.invokeMethod('rejectConnection', {'endpointId': endpointId});
  }

  static Future<void> cancelTransfer() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod('cancelTransfer');
    } catch (_) {}
  }

  static Future<void> stopAll() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod('stopAll');
    } catch (_) {}
  }
}
