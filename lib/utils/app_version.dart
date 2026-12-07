import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Single runtime source for installed application version and Android SDK level.
class AppVersion {
  AppVersion._();

  static const MethodChannel _channel = MethodChannel('aac_orientation');
  static const String _fallbackVersionName = '2.0.1';
  static const int _fallbackVersionCode = 20;

  static String _versionName = _fallbackVersionName;
  static int _versionCode = _fallbackVersionCode;
  static int _androidSdkInt = 0;

  static String get versionName => _versionName;
  static int get versionCode => _versionCode;
  static String get fullVersion => '$_versionName+$_versionCode';
  static int get androidSdkInt => _androidSdkInt;

  static Future<void> init() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final info = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getAppInfo')
          .timeout(const Duration(milliseconds: 300), onTimeout: () => null);
      if (info == null) return;
      final name = info['versionName']?.toString().trim();
      final code = (info['versionCode'] as num?)?.toInt();
      final sdk = (info['sdkInt'] as num?)?.toInt();
      if (name != null && name.isNotEmpty) _versionName = name;
      if (code != null && code > 0) _versionCode = code;
      if (sdk != null && sdk > 0) _androidSdkInt = sdk;
    } catch (_) {
      // Keep compile-time fallback in tests or if channel is unavailable.
    }
  }

  @visibleForTesting
  static void setForTesting({
    String versionName = _fallbackVersionName,
    int versionCode = _fallbackVersionCode,
    int androidSdkInt = 0,
  }) {
    _versionName = versionName;
    _versionCode = versionCode;
    _androidSdkInt = androidSdkInt;
  }

  @visibleForTesting
  static void resetForTesting() {
    _versionName = _fallbackVersionName;
    _versionCode = _fallbackVersionCode;
    _androidSdkInt = 0;
  }
}
