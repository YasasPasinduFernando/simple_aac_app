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
      for (var i = 0; i < 8; i++)
        AACCard(
          id: 'c_$i',
          label: 'Word $i',
          category: 'Social',
          colorValue: 0xFF9E9D24,
        ),
    ];
  });

  tearDown(() {
    HomePage.skipSplashForTesting = false;
    HomePage.initialCardsForTesting = null;
  });

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    Map<String, Object>? prefs,
  }) async {
    if (prefs != null) {
      SharedPreferences.setMockInitialValues({
        'has_completed_personalize_setup': true,
        ...prefs,
      });
    }
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(home: HomePage(key: UniqueKey())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  group('Dense Grid Overlay Label Suggestion Banner', () {
    testWidgets('hidden for < 4 columns and shown for >= 4 when overlay enabled',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 3, 'useImageOverlayLabel': true},
      );
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );

      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 4, 'useImageOverlayLabel': true},
      );
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsOneWidget,
      );
      expect(find.text('Make small cards easier to read'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('never shown when overlay setting is already disabled',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(384, 832),
        prefs: {'gridColumns': 6, 'useImageOverlayLabel': false},
      );
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );
    });

    testWidgets('Turn off overlay updates setting and hides banner immediately',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 4, 'useImageOverlayLabel': true},
      );

      final banner = find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner'));
      expect(banner, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dense_grid_overlay_turn_off_btn')));
      await tester.pumpAndSettle();

      expect(banner, findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('useImageOverlayLabel'), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Close persists dismissal across orientation changes and app restarts',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 5, 'useImageOverlayLabel': true},
      );
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('dense_grid_overlay_dismiss_btn')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('dense_grid_overlay_suggestion_dismissed'), isTrue);

      // Rotate to portrait
      tester.view.physicalSize = const Size(384, 832);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );

      // Simulate app restart (do not reset mock prefs)
      await pumpHome(tester, size: const Size(832, 384));
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );
    });

    testWidgets('changing Grid Columns resets dismissal while saving same value keeps it hidden',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {
          'gridColumns': 4,
          'useImageOverlayLabel': true,
          'dense_grid_overlay_suggestion_dismissed': true,
        },
      );
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );

      // Open drawer -> Grid Columns -> Apply same value (4)
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      final drawerScroll = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Grid Columns'),
        150,
        scrollable: drawerScroll,
      );
      await tester.tap(find.text('Grid Columns'));
      await tester.pumpAndSettle();
      final applyKey = find.byKey(const ValueKey('grid_dialog_apply'));
      await tester.ensureVisible(applyKey);
      await tester.pumpAndSettle();
      await tester.tap(applyKey);
      await tester.pumpAndSettle();
      if (find.byType(Drawer).evaluate().isNotEmpty) {
        Navigator.of(tester.element(find.byType(Drawer))).pop();
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );

      // Open drawer -> Grid Columns -> change 4 to 5 -> banner reappears
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Grid Columns'),
        150,
        scrollable: drawerScroll,
      );
      await tester.tap(find.text('Grid Columns'));
      await tester.pumpAndSettle();
      final preset5 = find.text('5').last;
      await tester.ensureVisible(preset5);
      await tester.pumpAndSettle();
      await tester.tap(preset5);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyKey);
      await tester.pumpAndSettle();
      await tester.tap(applyKey);
      await tester.pumpAndSettle();
      if (find.byType(Drawer).evaluate().isNotEmpty) {
        Navigator.of(tester.element(find.byType(Drawer))).pop();
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsOneWidget,
      );
    });

    testWidgets('suppressed in pinned mode and localized in Sinhala & Tamil',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 4, 'useImageOverlayLabel': true, 'language': 'si'},
      );
      expect(find.text('කුඩා කාඩ්පත් කියවීම පහසු කරන්න'), findsOneWidget);

      // Pin board -> banner hidden
      await tester.tap(find.text('Pin'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('dense_grid_overlay_suggestion_banner')),
        findsNothing,
      );

      await pumpHome(
        tester,
        size: const Size(832, 384),
        prefs: {'gridColumns': 4, 'useImageOverlayLabel': true, 'language': 'ta'},
      );
      expect(find.text('சிறிய அட்டைகளைப் படிக்க எளிதாக்குங்கள்'), findsOneWidget);
    });
  });
}
