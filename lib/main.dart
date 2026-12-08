import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'pages/home_page.dart';
import 'services/app_localization_service.dart';
import 'services/network_policy_service.dart';
import 'utils/app_version.dart';
import 'utils/theme_accessibility.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Strict offline requirement: Prevent GoogleFonts from ever making runtime network requests
  GoogleFonts.config.allowRuntimeFetching = false;

  // Initialize application offline gate (default: false/offline), theme, version, and localization in parallel
  await Future.wait([
    NetworkPolicyService.instance.init(),
    ThemeAccessibility.initDarkMode(),
    AppVersion.init(),
    AppLocalization.init(),
  ]);

  // Adaptive bounded image cache based on Android memoryClass to protect 1-2 GB devices
  // while keeping smooth scrolling on higher-RAM devices.
  int imageCacheBytes = 48 * 1024 * 1024;
  int imageCacheCount = 180;
  if (Platform.isAndroid) {
    try {
      const backupChannel = MethodChannel('aac_backup');
      final memClassMb = await backupChannel
          .invokeMethod<int>('getDeviceMemoryClassMb')
          .timeout(const Duration(milliseconds: 300), onTimeout: () => null);
      if (memClassMb != null) {
        if (memClassMb >= 256) {
          imageCacheBytes = 96 * 1024 * 1024;
          imageCacheCount = 250;
        } else if (memClassMb >= 192) {
          imageCacheBytes = 64 * 1024 * 1024;
          imageCacheCount = 200;
        } else {
          imageCacheBytes = 40 * 1024 * 1024;
          imageCacheCount = 150;
        }
      }
    } catch (_) {}
  }
  PaintingBinding.instance.imageCache.maximumSizeBytes = imageCacheBytes;
  PaintingBinding.instance.imageCache.maximumSize = imageCacheCount;

  // Android Photo Picker enablement
  final imagePickerImplementation = ImagePickerPlatform.instance;
  if (imagePickerImplementation is ImagePickerAndroid) {
    imagePickerImplementation.useAndroidPhotoPicker = true;
  }

  HomePage.enablePersonalizeInit = true;
  HomePage.enableTutorialInit = true;
  HomePage.enableStartupTipsInit = true;

  runApp(const AACApp());
}

class AACApp extends StatelessWidget {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const AACApp({Key? key}) : super(key: key);

  @visibleForTesting
  static ThemeData buildTheme(Brightness brightness) => _buildTheme(brightness);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seed = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0288D1);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: isDark ? const Color(0xFF161A20) : null,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF111418) : colorScheme.surface,
      drawerTheme: DrawerThemeData(
        backgroundColor: isDark ? const Color(0xFF161A20) : null,
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 1 : 2,
        margin: const EdgeInsets.all(4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 4,
        backgroundColor: isDark ? const Color(0xFF1C2128) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return isDark ? Colors.grey.shade500 : Colors.grey.shade400;
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeAccessibility.darkModeNotifier,
      builder: (context, isDark, _) {
        return ValueListenableBuilder<String>(
          valueListenable: AppLocalization.appLanguageNotifier,
          builder: (context, _, __) {
            return MaterialApp(
              navigatorKey: navigatorKey,
              title: 'Simple AAC Sri Lanka',
              debugShowCheckedModeBanner: false,
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              theme: _buildTheme(Brightness.light),
              darkTheme: _buildTheme(Brightness.dark),
              home: const HomePage(),
            );
          },
        );
      },
    );
  }
}
