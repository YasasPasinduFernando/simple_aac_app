import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NearbyEnvironmentStatus {
  final bool hasGms;
  final bool isBluetoothEnabled;
  final bool isWifiEnabled;
  final bool hasPermissions;
  final List<String> missingPermissions;
  final int sdkInt;

  const NearbyEnvironmentStatus({
    required this.hasGms,
    required this.isBluetoothEnabled,
    required this.isWifiEnabled,
    required this.hasPermissions,
    required this.missingPermissions,
    required this.sdkInt,
  });

  bool get isReady =>
      hasGms && isBluetoothEnabled && isWifiEnabled && hasPermissions;

  factory NearbyEnvironmentStatus.fromMap(Map<dynamic, dynamic> map) {
    final missing = (map['missingPermissions'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    return NearbyEnvironmentStatus(
      hasGms: map['hasGms'] as bool? ?? false,
      isBluetoothEnabled: map['isBluetoothEnabled'] as bool? ?? false,
      isWifiEnabled: map['isWifiEnabled'] as bool? ?? false,
      hasPermissions: map['hasPermissions'] as bool? ?? false,
      missingPermissions: missing,
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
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

class NearbyEvent {
  final String type;
  final Map<String, dynamic> data;

  const NearbyEvent({required this.type, required this.data});
}

/// Lightweight Android-only transport wrapper around Google Nearby Connections
/// (`Strategy.P2P_POINT_TO_POINT`) via `aac_nearby` MethodChannel/EventChannel.
class NearbySharingService {
  static const MethodChannel _channel = MethodChannel('aac_nearby');
  static const EventChannel _eventChannel = EventChannel('aac_nearby_events');

  @visibleForTesting
  static Future<NearbyEnvironmentStatus> Function()? environmentCheckOverride;

  static bool get isSupportedPlatform => !kIsWeb && Platform.isAndroid;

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
        isBluetoothEnabled: false,
        isWifiEnabled: false,
        hasPermissions: false,
        missingPermissions: [],
        sdkInt: 0,
      );
    }
    final raw = await _channel.invokeMapMethod<dynamic, dynamic>('checkEnvironment');
    return NearbyEnvironmentStatus.fromMap(raw ?? const {});
  }

  static Future<bool> requestPermissions() async {
    if (!isSupportedPlatform) return false;
    final ok = await _channel.invokeMethod<bool>('requestPermissions');
    return ok ?? false;
  }

  static Future<void> startAdvertising({
    String deviceName = 'Simple AAC Device',
  }) async {
    await _channel.invokeMethod('startAdvertising', {'deviceName': deviceName});
  }

  static Future<void> startDiscovery() async {
    await _channel.invokeMethod('startDiscovery');
  }

  static Future<void> connectToEndpoint({
    required String endpointId,
    required String filePath,
    String senderName = 'Simple AAC Device',
  }) async {
    await _channel.invokeMethod('connectToEndpoint', {
      'endpointId': endpointId,
      'filePath': filePath,
      'senderName': senderName,
    });
  }

  static Future<void> acceptConnection(String endpointId) async {
    await _channel.invokeMethod('acceptConnection', {'endpointId': endpointId});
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
