import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/services/app_localization_service.dart';
import 'package:simple_aac_app/services/personalize_service.dart';
import 'package:simple_aac_app/services/tutorial_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<AACCard> buildCards() => [
        AACCard(
          id: 'c_sad',
          label: 'Sad',
          category: 'Feelings',
          colorValue: Colors.lightBlue.value,
        ),
        AACCard(
          id: 'default_folder',
          label: 'Default',
          category: 'Folders',
          colorValue: Colors.blue.value,
          subCards: [
            AACCard(
              id: 'sub_1',
              label: 'Sub',
              category: 'Folders',
              colorValue: Colors.blue.value,
            ),
          ],
        ),
        AACCard(
          id: 'more_folder',
          label: 'More',
          category: 'Folders',
          colorValue: Colors.indigo.value,
          subCards: [
            AACCard(
              id: 'sub_2',
              label: 'Sub 2',
              category: 'Folders',
              colorValue: Colors.indigo.value,
            ),
          ],
        ),
      ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PersonalizeService.prefPersonalizeCompleted: true,
      TutorialService.prefCompleted: true,
      'showTtsInput': false,
      'feature_tips_enabled': false,
    });
    await AppLocalization.init();
    await AppLocalization.setAppLanguage('si');
    HomePage.initialCardsForTesting = buildCards();
    HomePage.injectedStartupDelayForTesting = null;
    HomePage.forceStartupErrorForTesting = false;
  });

  tearDown(() async {
    HomePage.initialCardsForTesting = null;
    HomePage.injectedStartupDelayForTesting = null;
    HomePage.forceStartupErrorForTesting = false;
    await AppLocalization.setAppLanguage('en');
  });

  test('computeDragFeedbackSize preserves aspect ratio uniformly across all sizes', () {
    const portraitViewport = Size(384, 832);
    const landscapeViewport = Size(832, 384);

    final cases = <({Size source, Size viewport, String label})>[
      (source: const Size(352, 220), viewport: portraitViewport, label: 'Portrait 1-col'),
      (source: const Size(171, 171), viewport: portraitViewport, label: 'Portrait 2-col square'),
      (source: const Size(110, 110), viewport: portraitViewport, label: 'Portrait 3-col square'),
      (source: const Size(62, 62), viewport: portraitViewport, label: 'Portrait 5-col small'),
      (source: const Size(18, 18), viewport: portraitViewport, label: 'Portrait 15-col tiny'),
      (source: const Size(9, 9), viewport: portraitViewport, label: 'Portrait 30-col tiny'),
      (source: const Size(700, 210), viewport: landscapeViewport, label: 'Landscape 1-col wide'),
      (source: const Size(330, 195), viewport: landscapeViewport, label: 'Landscape 2-col'),
      (source: const Size(108, 95), viewport: landscapeViewport, label: 'Landscape 6-col'),
      (source: const Size(24, 24), viewport: landscapeViewport, label: 'Landscape 15-col tiny'),
    ];

    for (final c in cases) {
      final result = computeDragFeedbackSize(c.source, c.viewport);
      final srcRatio = c.source.width / c.source.height;
      final outRatio = result.width / result.height;
      expect(
        outRatio,
        closeTo(srcRatio, 0.001),
        reason: '${c.label} must preserve aspect ratio',
      );
      expect(
        result.width,
        lessThanOrEqualTo(c.viewport.width * 0.70 + 0.01),
        reason: '${c.label} width must fit comfortably in viewport',
      );
      expect(
        result.height,
        lessThanOrEqualTo(c.viewport.height * 0.55 + 0.01),
        reason: '${c.label} height must fit comfortably in viewport',
      );
      // Small cards must not be inflated beyond 1.04x
      if (c.source.width <= c.viewport.width * 0.5 &&
          c.source.height <= c.viewport.height * 0.5) {
        expect(
          result.width / c.source.width,
          closeTo(1.04, 0.001),
          reason: '${c.label} should use subtle 1.04x lift',
        );
      }
      // Reduced motion uses 1.0x when fitting
      final reduced = computeDragFeedbackSize(
        c.source,
        c.viewport,
        disableAnimations: true,
      );
      expect(reduced.width / reduced.height, closeTo(srcRatio, 0.001));
    }
  });

  Future<Size> measureDragFeedbackForCard(
    WidgetTester tester, {
    required Size surfaceSize,
    required int columns,
    required String cardId,
  }) async {
    SharedPreferences.setMockInitialValues({
      PersonalizeService.prefPersonalizeCompleted: true,
      TutorialService.prefCompleted: true,
      'showTtsInput': false,
      'feature_tips_enabled': false,
      'gridColumnsPortrait': columns,
      'gridColumnsLandscape': columns,
    });
    HomePage.initialCardsForTesting = buildCards();

    await tester.binding.setSurfaceSize(surfaceSize);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(key: UniqueKey()),
      ),
    );
    await tester.pumpAndSettle();

    // Enter Edit Mode via menu drawer -> Enable Edit Mode
    final menuFinder = find.byIcon(Icons.menu_rounded);
    expect(menuFinder, findsWidgets);
    await tester.tap(menuFinder.first);
    await tester.pumpAndSettle();

    final editLabel = AppStrings.current.t('settings.enableEditMode');
    final drawerScrollable = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    if (find.text(editLabel).evaluate().isEmpty &&
        drawerScrollable.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        find.text(editLabel),
        120,
        scrollable: drawerScrollable.first,
      );
    }
    expect(find.text(editLabel), findsOneWidget);
    await tester.tap(find.text(editLabel));
    await tester.pumpAndSettle();

    final handleFinder = find.byKey(ValueKey('card_drag_handle_$cardId'));
    expect(handleFinder, findsOneWidget);

    final start = tester.getCenter(handleFinder);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(20, 10));
    await tester.pump();

    final feedbackBox = find.byKey(const ValueKey('drag_card_feedback_box'));
    expect(feedbackBox, findsOneWidget);
    final feedbackSize = tester.getSize(feedbackBox);

    await gesture.up();
    await tester.pumpAndSettle();
    return feedbackSize;
  }

  testWidgets(
    'Default folder and ordinary card produce identical proportional drag feedback in Landscape 6-col',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sadSize = await measureDragFeedbackForCard(
        tester,
        surfaceSize: const Size(832, 384),
        columns: 6,
        cardId: 'c_sad',
      );
      final defaultFolderSize = await measureDragFeedbackForCard(
        tester,
        surfaceSize: const Size(832, 384),
        columns: 6,
        cardId: 'default_folder',
      );

      expect(defaultFolderSize.width, closeTo(sadSize.width, 0.5));
      expect(defaultFolderSize.height, closeTo(sadSize.height, 0.5));
    },
  );

  testWidgets(
    'Landscape 1-col drag feedback scales proportionally instead of shrinking to a tiny strip',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final feedbackSize = await measureDragFeedbackForCard(
        tester,
        surfaceSize: const Size(832, 384),
        columns: 1,
        cardId: 'c_sad',
      );

      // Must scale proportionally (not old 220dp cap) and fit viewport bounds
      expect(feedbackSize.width, greaterThan(300.0));
      expect(feedbackSize.width, lessThanOrEqualTo(832 * 0.70 + 1.0));
      expect(feedbackSize.height, lessThanOrEqualTo(384 * 0.55 + 1.0));
    },
  );
}
