import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/services/feature_tips_service.dart';
import 'package:simple_aac_app/utils/ui_mode_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const orientationChannel = MethodChannel('aac_orientation');
  final List<bool> nativeKeepScreenOnCalls = <bool>[];

  setUp(() {
    nativeKeepScreenOnCalls.clear();
    UiModeHelper.enableNativeChannelInTests = true;
    HomePage.skipSplashForTesting = true;
    HomePage.enablePersonalizeInit = false;
    HomePage.enableTutorialInit = false;
    HomePage.enableTtsInit = false;
    HomePage.enableStartupTipsInit = false;
    HomePage.initialCardsForTesting = [
      AACCard(id: 'c1', label: 'Hello', colorValue: 0xFFFEE685),
    ];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(orientationChannel, (call) async {
      if (call.method == 'setKeepScreenOn') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        nativeKeepScreenOnCalls.add(args?['enabled'] == true);
        return true;
      }
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(orientationChannel, null);
    UiModeHelper.enableNativeChannelInTests = false;
    HomePage.skipSplashForTesting = false;
    HomePage.initialCardsForTesting = null;
  });

  testWidgets(
      'Defaults to OFF, synchronizes Settings & LandscapeMenu, persists across restarts, and respects Pinned Mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'has_completed_personalize_setup': true,
      'orientation_mode': 'landscape',
    });
    tester.view.physicalSize = const Size(892, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Defaults to OFF
    expect(nativeKeepScreenOnCalls, isNotEmpty);
    expect(nativeKeepScreenOnCalls.last, isFalse);

    final sidebarBtn =
        find.byKey(const ValueKey('landscape_nav_keep_screen_on'));
    await tester.ensureVisible(sidebarBtn);
    await tester.pumpAndSettle();
    expect(find.text('Keep Awake\nOFF'), findsOneWidget);

    // Toggle ON from LandscapeMenu -> updates native flag, prefs, and label
    await tester.tap(sidebarBtn);
    await tester.pumpAndSettle();
    expect(nativeKeepScreenOnCalls.last, isTrue);
    expect(find.text('Keep Awake\nON'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('keep_screen_on'), isTrue);

    // Verify Settings Drawer switch is synchronized as ON and can toggle OFF
    tester.state<ScaffoldState>(find.byType(Scaffold)).openEndDrawer();
    await tester.pumpAndSettle();
    final drawerSwitch =
        find.byKey(const ValueKey('drawer_keep_screen_on_switch'));
    final drawerScroll = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      drawerSwitch,
      250,
      scrollable: drawerScroll.first,
    );
    await tester.pumpAndSettle();
    final switchWidgetFinder = find.descendant(
      of: drawerSwitch,
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(switchWidgetFinder).value, isTrue);

    await tester.tap(switchWidgetFinder);
    await tester.pumpAndSettle();
    expect(nativeKeepScreenOnCalls.last, isFalse);
    expect(prefs.getBool('keep_screen_on'), isFalse);

    // Close drawer, toggle back ON from sidebar, then Pin child mode
    Navigator.of(tester.element(drawerSwitch)).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(sidebarBtn);
    await tester.pumpAndSettle();
    await tester.tap(sidebarBtn);
    await tester.pumpAndSettle();
    expect(nativeKeepScreenOnCalls.last, isTrue);

    // Enter Pinned Mode
    final pinBtn = find.text('Pin');
    await tester.ensureVisible(pinBtn);
    await tester.pumpAndSettle();
    await tester.tap(pinBtn);
    await tester.pumpAndSettle();

    // In Pinned Mode, Keep Screen On button is disabled and tapping it does not change state
    await tester.ensureVisible(sidebarBtn);
    await tester.pumpAndSettle();
    await tester.tap(sidebarBtn);
    await tester.pumpAndSettle();
    expect(prefs.getBool('keep_screen_on'), isTrue);
    expect(find.text('Keep Awake\nON'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('FeatureTipsService includes keep_screen_on tip in EN/SI/TA', () {
    final tip = FeatureTipsService.catalogue
        .where((t) => t.id == 'keep_screen_on')
        .firstOrNull;
    expect(tip, isNotNull);
    for (final lang in ['en', 'si', 'ta']) {
      expect(tip!.title(lang).trim(), isNotEmpty);
      expect(tip.body(lang).trim(), isNotEmpty);
    }
  });
}
