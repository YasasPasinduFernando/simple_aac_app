import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/home_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HomePage.skipSplashForTesting = true;
    HomePage.enablePersonalizeInit = false;
    HomePage.enableTutorialInit = false;
    HomePage.enableTtsInit = false;
    HomePage.initialCardsForTesting = [
      for (var i = 0; i < 12; i++)
        AACCard(
          id: 'c_$i',
          label: 'Card $i',
          category: 'Social',
          colorValue: 0xFF9E9D24,
        ),
    ];
  });

  tearDown(() {
    HomePage.skipSplashForTesting = false;
    HomePage.initialCardsForTesting = null;
  });

  group('computeGentleGridRowSnapOffset', () {
    test('snaps to nearest row when stopped between rows', () {
      // rowStride = 152 (140 + 12)
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 70,
          minScrollExtent: 0,
          maxScrollExtent: 450,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        0.0,
      );
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 90,
          minScrollExtent: 0,
          maxScrollExtent: 450,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        152.0,
      );
    });

    test('returns null when already aligned or within threshold', () {
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 155,
          minScrollExtent: 0,
          maxScrollExtent: 450,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        isNull,
      );
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 1.5,
          minScrollExtent: 0,
          maxScrollExtent: 450,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        isNull,
      );
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 449,
          minScrollExtent: 0,
          maxScrollExtent: 450,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        isNull,
      );
    });

    test('snaps to maxScrollExtent when closer to bottom than row boundary', () {
      // nearestRow = 2 -> 304, maxScrollExtent = 324, pixels = 318
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 318,
          minScrollExtent: 0,
          maxScrollExtent: 324,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        324.0,
      );
    });

    test('returns null when card is taller than viewport or not scrollable', () {
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 50,
          minScrollExtent: 0,
          maxScrollExtent: 300,
          cardHeight: 350,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        isNull,
      );
      expect(
        computeGentleGridRowSnapOffset(
          pixels: 0,
          minScrollExtent: 0,
          maxScrollExtent: 0,
          cardHeight: 140,
          spacing: 12,
          padding: 12,
          viewportHeight: 320,
        ),
        isNull,
      );
    });
  });

  group('HomePage Gentle Row Alignment Widget Tests', () {
    Future<void> pumpHome(
      WidgetTester tester, {
      required Size size,
      bool disableAnimations = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        'has_completed_personalize_setup': true,
        'gridColumns': 2,
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              disableAnimations: disableAnimations,
            ),
            child: const HomePage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    testWidgets('gently settles grid after manual drag in landscape',
        (tester) async {
      await pumpHome(tester, size: const Size(832, 384));

      final gridFinder = find.byType(GridView);
      expect(gridFinder, findsOneWidget);

      // Drag less than half a row -> gently settles back to row 0 (0.0)
      await tester.drag(gridFinder, const Offset(0, -90));
      await tester.pumpAndSettle();

      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: gridFinder, matching: find.byType(Scrollable)),
      );
      expect(scrollable.position.pixels, closeTo(0.0, 1.0));

      // Drag past half a row -> gently settles forward onto row 1 (> 180.0)
      await tester.drag(gridFinder, const Offset(0, -190));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(180.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('respects reduced motion (disableAnimations) without snapping',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        disableAnimations: true,
      );

      final gridFinder = find.byType(GridView);
      await tester.drag(gridFinder, const Offset(0, -70));
      await tester.pump();
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: gridFinder, matching: find.byType(Scrollable)),
      );
      final beforeSettle = scrollable.position.pixels;
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, closeTo(beforeSettle, 1.0));
      expect(tester.takeException(), isNull);
    });
  });
}
