import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/services/caregiver_lock_service.dart';
import 'package:simple_aac_app/services/external_import_service.dart';
import 'package:simple_aac_app/services/feature_tips_service.dart';
import 'package:simple_aac_app/widgets/dialog_scrollbar.dart';
import 'package:simple_aac_app/widgets/feature_tips_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FeatureTipsService.resetForTesting();
    ExternalImportService.resetStateForTesting();
    CaregiverLockService.resetForTesting();
    HomePage.skipSplashForTesting = true;
    HomePage.enablePersonalizeInit = false;
    HomePage.enableTutorialInit = false;
    HomePage.enableTtsInit = false;
    HomePage.enableStartupTipsInit = true;
    HomePage.initialCardsForTesting = [
      AACCard(id: 'c1', label: 'Hello', colorValue: 0xFFFEE685),
    ];
  });

  tearDown(() {
    HomePage.enableStartupTipsInit = false;
    HomePage.skipSplashForTesting = false;
    HomePage.initialCardsForTesting = null;
    FeatureTipsService.resetForTesting();
    ExternalImportService.resetStateForTesting();
    CaregiverLockService.resetForTesting();
  });

  group('FeatureTipsService', () {
    test('rotates across fresh sessions and suppresses within same session',
        () async {
      SharedPreferences.setMockInitialValues({});
      final idx1 = await FeatureTipsService.instance.consumeNextStartupTipIndex();
      expect(idx1, 0);

      // Same session -> suppressed
      final sameSession =
          await FeatureTipsService.instance.consumeNextStartupTipIndex();
      expect(sameSession, isNull);

      // Fresh session -> rotates to next tip
      FeatureTipsService.resetForTesting(lastTipIndex: idx1!);
      final idx2 = await FeatureTipsService.instance.consumeNextStartupTipIndex();
      expect(idx2, 1);
    });

    test('respects disabled preference across restarts', () async {
      SharedPreferences.setMockInitialValues({
        FeatureTipsService.prefShowStartupTips: false,
      });
      final idx = await FeatureTipsService.instance.consumeNextStartupTipIndex();
      expect(idx, isNull);
    });

    test('all catalogue tips have unique IDs and non-empty EN/SI/TA copy', () {
      const tips = FeatureTipsService.catalogue;
      expect(tips.length, greaterThanOrEqualTo(25));
      final ids = <String>{};
      for (final tip in tips) {
        expect(ids.add(tip.id), isTrue, reason: 'Duplicate tip id: ${tip.id}');
        for (final lang in ['en', 'si', 'ta']) {
          expect(tip.title(lang).trim(), isNotEmpty);
          expect(tip.body(lang).trim(), isNotEmpty);
        }
      }
    });
  });

  group('FeatureTipsDialog & HomePage Integration', () {
    testWidgets(
        'Shows once per session, supports Next/Previous/Close, does not reappear on rotation',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'has_completed_personalize_setup': true,
      });
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pumpAndSettle();

      expect(find.byType(FeatureTipsDialog), findsOneWidget);
      expect(find.text('1 / ${FeatureTipsService.catalogue.length}'),
          findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('feature_tip_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('2 / ${FeatureTipsService.catalogue.length}'),
          findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('feature_tip_prev_btn')));
      await tester.pumpAndSettle();
      expect(find.text('1 / ${FeatureTipsService.catalogue.length}'),
          findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('feature_tip_close_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(FeatureTipsDialog), findsNothing);

      // Simulate orientation change -> must NOT reappear in same session
      tester.view.physicalSize = const Size(892, 412);
      await tester.pumpAndSettle();
      expect(find.byType(FeatureTipsDialog), findsNothing);
    });

    testWidgets(
        'Unchecking Show tips on startup persists, and Settings can re-enable and browse manually',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'has_completed_personalize_setup': true,
      });
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pumpAndSettle();

      expect(find.byType(FeatureTipsDialog), findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey('feature_tips_startup_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('feature_tip_close_btn')));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(FeatureTipsService.prefShowStartupTips), isFalse);

      // Re-open Settings Drawer -> scroll to Show Tips on Startup & Feature Tips
      tester.state<ScaffoldState>(find.byType(Scaffold)).openEndDrawer();
      await tester.pumpAndSettle();

      final drawerScroll = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      );
      final switchFinder = find.text('Show Tips on Startup');
      await tester.scrollUntilVisible(
        switchFinder,
        300,
        scrollable: drawerScroll.first,
      );
      await tester.pumpAndSettle();
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(prefs.getBool(FeatureTipsService.prefShowStartupTips), isTrue);

      final manualItem = find.byKey(const ValueKey('drawer_feature_tips_item'));
      await tester.scrollUntilVisible(
        manualItem,
        200,
        scrollable: drawerScroll.first,
      );
      await tester.pumpAndSettle();
      await tester.tap(manualItem);
      await tester.pumpAndSettle();

      expect(find.byType(FeatureTipsDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Suppressed during active external import', (tester) async {
      ExternalImportService.tryBeginOperation('op_import_1');
      SharedPreferences.setMockInitialValues({
        'has_completed_personalize_setup': true,
      });
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pumpAndSettle();
      expect(find.byType(FeatureTipsDialog), findsNothing);
    });

    testWidgets(
        'Renders cleanly in EN, SI, TA on 640x360 landscape with DialogScrollbar',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final lang in ['en', 'si', 'ta']) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => FeatureTipsDialog(
                  initialIndex: 0,
                  language: lang,
                  showStartupTips: true,
                  onShowStartupTipsChanged: (_) {},
                  onShowMe: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DialogScrollbar), findsOneWidget);
        expect(find.text(FeatureTipsService.catalogue[0].title(lang)),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'Responsive layout keeps Close button unclipped and fits without scrolling on normal viewports',
      (tester) async {
        addTearDown(tester.view.reset);

        final viewports = <({Size size, String label, bool dark, double scale})>[
          (size: const Size(384, 832), label: 'Phone Portrait', dark: false, scale: 1.0),
          (size: const Size(832, 384), label: 'Phone Landscape', dark: true, scale: 1.0),
          (size: const Size(1024, 768), label: 'Tablet Landscape', dark: false, scale: 1.0),
          (size: const Size(360, 640), label: 'Small Phone 1.35x', dark: true, scale: 1.35),
        ];

        // Tip 22 (index 22 = 23/28) is the Orientation & Sidebar tip with action button
        for (final vp in viewports) {
          tester.view.physicalSize = vp.size;
          tester.view.devicePixelRatio = 1.0;

          for (final lang in ['en', 'si', 'ta']) {
            await tester.pumpWidget(
              MaterialApp(
                theme: vp.dark ? ThemeData.dark() : ThemeData.light(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: vp.size,
                    textScaler: TextScaler.linear(vp.scale),
                  ),
                  child: Scaffold(
                    body: FeatureTipsDialog(
                      initialIndex: 22,
                      language: lang,
                      showStartupTips: true,
                      onShowStartupTipsChanged: (_) {},
                      onShowMe: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final closeBtn = find.byKey(const ValueKey('feature_tip_close_btn'));
            expect(closeBtn, findsOneWidget, reason: '${vp.label} ($lang)');
            final closeRect = tester.getRect(closeBtn);
            expect(closeRect.bottom, lessThanOrEqualTo(vp.size.height),
                reason: '${vp.label} ($lang) Close button must not clip bottom');
            expect(closeRect.right, lessThanOrEqualTo(vp.size.width),
                reason: '${vp.label} ($lang) Close button must not clip right');

            // Under normal 1.0x text scale, content should fit without scrolling
            if (vp.scale == 1.0) {
              final scrollable = tester.widget<SingleChildScrollView>(
                find.descendant(
                  of: find.byType(FeatureTipsDialog),
                  matching: find.byType(SingleChildScrollView),
                ),
              );
              expect(
                scrollable.controller?.position.maxScrollExtent ?? 0.0,
                lessThanOrEqualTo(1.0),
                reason: '${vp.label} ($lang) should fit without scrolling',
              );
            }
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test('All 28 tips have non-empty valid UTF-8 strings in EN, SI, TA', () {
      expect(FeatureTipsService.catalogue.length, 28);
      for (final tip in FeatureTipsService.catalogue) {
        for (final lang in ['en', 'si', 'ta']) {
          final title = tip.title(lang);
          final body = tip.body(lang);
          expect(title.trim().isNotEmpty, isTrue, reason: '${tip.id} $lang title');
          expect(body.trim().isNotEmpty, isTrue, reason: '${tip.id} $lang body');
          expect(title.contains('\uFFFD'), isFalse);
          expect(body.contains('\uFFFD'), isFalse);
        }
      }
    });
  });
}
