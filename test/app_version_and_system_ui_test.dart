import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/utils/app_version.dart';
import 'package:simple_aac_app/utils/ui_mode_helper.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppVersion.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('aac_orientation'), null);
  });

  test('AppVersion.setForTesting synchronizes CardPackageService.appVersion', () {
    AppVersion.setForTesting(versionName: '2.0.1', versionCode: 20, androidSdkInt: 36);
    expect(AppVersion.versionName, '2.0.1');
    expect(AppVersion.versionCode, 20);
    expect(AppVersion.fullVersion, '2.0.1+20');
    expect(CardPackageService.appVersion, '2.0.1+20');
  });

  testWidgets('HomeDrawer Settings header and About row show consistent AppVersion', (tester) async {
    AppVersion.setForTesting(versionName: '2.0.1', versionCode: 20, androidSdkInt: 36);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeDrawer(
            selectedCategory: 'All',
            currentLanguageLabel: 'English',
            gridColumns: 2,
            visibleCardsLabel: 'All cards',
            isEditMode: false,
            showTtsInput: true,
            orientationLabel: 'Portrait',
            fullScreen: false,
            headerColor: Colors.blue,
            headerTextColor: Colors.white,
            hideTtsText: false,
            useImageOverlayLabel: false,
            applyTextColorToCards: false,
            isDarkMode: false,
            isColorBlindMode: false,
            primaryColorSwatch: Colors.blue,
            textColorSwatch: Colors.white,
            backgroundColorSwatch: Colors.white,
            cardTextColorSwatch: Colors.black,
            isOnlineEnabled: false,
            onToggleOnline: (_) {},
            onToggleDarkMode: (_) {},
            onChangeColorBlindMode: (_) {},
            onSelectCategory: () {},
            onAddCategory: () {},
            onToggleEdit: () {},
            onToggleTtsInput: () {},
            onToggleTtsText: () {},
            onToggleCardImageLabel: () {},
            onToggleApplyTextColorToCards: () {},
            onChangeOrientation: () {},
            onPickPrimaryColor: () {},
            onPickTextColor: () {},
            onPickBackgroundColor: () {},
            onShowTtsBarSize: () {},
            onToggleFullScreen: () {},
            onShowLanguage: () {},
            onShowGrid: () {},
            onShowVisibleCount: () {},
            onBackup: () {},
            onRestore: () {},
            onResetSettings: () {},
            onShowAbout: () {},
            isCaregiverLockEnabled: false,
            onToggleCaregiverLock: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('v2.0.1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('About Simple AAC'), 300);
    expect(find.text('Version 2.0.1'), findsOneWidget);
    expect(find.text('Version 1.1.0'), findsNothing);
  });

  test('UiModeHelper.buildOverlayStyle enforces readable contrast across Light, Dark, Custom, and API 24-26', () {
    // API 36 Light mode
    AppVersion.setForTesting(androidSdkInt: 36);
    final lightStyle = UiModeHelper.buildOverlayStyle(
      isDark: false,
      navigationBarColor: Colors.white,
      statusBarColor: const Color(0xFF0277BD),
    );
    expect(lightStyle.systemNavigationBarIconBrightness, Brightness.dark);
    expect(lightStyle.systemNavigationBarColor, Colors.white);
    expect(lightStyle.systemNavigationBarContrastEnforced, isFalse);
    expect(lightStyle.statusBarIconBrightness, Brightness.light);

    // API 36 Dark mode
    final darkStyle = UiModeHelper.buildOverlayStyle(
      isDark: true,
      navigationBarColor: const Color(0xFF111418),
      statusBarColor: const Color(0xFF1B263B),
    );
    expect(darkStyle.systemNavigationBarIconBrightness, Brightness.light);
    expect(darkStyle.systemNavigationBarColor, const Color(0xFF111418));
    expect(darkStyle.systemNavigationBarContrastEnforced, isFalse);

    // Custom light theme background
    final customLightStyle = UiModeHelper.buildOverlayStyle(
      isDark: false,
      navigationBarColor: const Color(0xFFFFF8E1),
      statusBarColor: const Color(0xFFFFD54F),
    );
    expect(customLightStyle.systemNavigationBarIconBrightness, Brightness.dark);
    expect(customLightStyle.statusBarIconBrightness, Brightness.dark);

    // Android 7 (API 24) fallback: dark nav bar with light icons instead of white-on-white
    AppVersion.setForTesting(androidSdkInt: 24);
    final api24LightStyle = UiModeHelper.buildOverlayStyle(
      isDark: false,
      navigationBarColor: Colors.white,
    );
    expect(api24LightStyle.systemNavigationBarColor, const Color(0xFF1A1C1E));
    expect(api24LightStyle.systemNavigationBarIconBrightness, Brightness.light);
  });
}
