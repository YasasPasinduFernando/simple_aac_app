import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_version.dart';

class UiModeHelper {
  static const MethodChannel _orientationChannel =
      MethodChannel('aac_orientation');

  @visibleForTesting
  static bool enableNativeChannelInTests = false;

  static void applyOrientation(String mode) {
    final isLandscape = mode == 'landscape';

    // 1. Cross-platform Flutter system orientation (for non-Android, web, and tests)
    SystemChrome.setPreferredOrientations(isLandscape
        ? [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]
        : [
            DeviceOrientation.portraitUp,
          ]);

    // 2. Android native SENSOR_LANDSCAPE orientation:
    //    Allows physical 180° rotation between Landscape Left and Landscape Right
    //    even when Android system Auto-rotate is locked/OFF.
    if (_shouldUseNativeChannel) {
      _orientationChannel
          .invokeMethod('setOrientation', {'mode': mode})
          .catchError((_) {});
    }
  }

  static bool get _shouldUseNativeChannel {
    try {
      return (!kIsWeb && Platform.isAndroid) || enableNativeChannelInTests;
    } catch (_) {
      return false;
    }
  }

  /// Builds a contrast-safe [SystemUiOverlayStyle] for Light, Dark, and custom
  /// themes across Android 7 (API 24) through Android 16 (API 36).
  static SystemUiOverlayStyle buildOverlayStyle({
    required bool isDark,
    Color? navigationBarColor,
    Color? statusBarColor,
  }) {
    final effectiveNavBg = navigationBarColor ??
        (isDark ? const Color(0xFF111418) : const Color(0xFFFAF9FD));
    final navIsLight =
        ThemeData.estimateBrightnessForColor(effectiveNavBg) == Brightness.light;

    // Android 7.0-8.0 (API 24-26) does not support dark navigation bar icons
    // (windowLightNavigationBar was added in API 27). Use a dark bar so light
    // icons remain readable instead of white-on-white.
    final sdkInt = AppVersion.androidSdkInt;
    final legacyAndroidWithoutLightNav = sdkInt > 0 && sdkInt < 27;

    final resolvedNavColor = (legacyAndroidWithoutLightNav && navIsLight)
        ? const Color(0xFF1A1C1E)
        : effectiveNavBg;
    final resolvedNavIconBrightness =
        (legacyAndroidWithoutLightNav || !navIsLight)
            ? Brightness.light
            : Brightness.dark;

    final statusIsLight = statusBarColor != null
        ? ThemeData.estimateBrightnessForColor(statusBarColor) ==
            Brightness.light
        : !isDark;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          statusIsLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: statusIsLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: resolvedNavColor,
      systemNavigationBarIconBrightness: resolvedNavIconBrightness,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static void applySystemUi(
    bool fullScreen, {
    bool isDark = false,
    Color? navigationBarColor,
    Color? statusBarColor,
  }) {
    if (fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    SystemChrome.setSystemUIOverlayStyle(
      buildOverlayStyle(
        isDark: isDark,
        navigationBarColor: navigationBarColor,
        statusBarColor: statusBarColor,
      ),
    );
  }

  static void applyKeepScreenOn(bool enabled) {
    if (_shouldUseNativeChannel) {
      _orientationChannel
          .invokeMethod('setKeepScreenOn', {'enabled': enabled})
          .catchError((_) {});
    }
  }
}
