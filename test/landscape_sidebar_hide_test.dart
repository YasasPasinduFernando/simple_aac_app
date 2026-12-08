import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/services/personalize_service.dart';
import 'package:simple_aac_app/services/tutorial_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<AACCard> sampleCards() => [
        AACCard(
          id: 'c_hello',
          label: 'Hello',
          category: 'Social',
          colorValue: Colors.blue.value,
        ),
        AACCard(
          id: 'c_happy',
          label: 'Happy',
          category: 'Feelings',
          colorValue: Colors.amber.value,
        ),
        AACCard(
          id: 'c_sad',
          label: 'Sad',
          category: 'Feelings',
          colorValue: Colors.lightBlue.value,
        ),
        AACCard(
          id: 'c_play',
          label: 'Play',
          category: 'Activities',
          colorValue: Colors.green.value,
        ),
      ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PersonalizeService.prefPersonalizeCompleted: true,
      TutorialService.prefCompleted: true,
      'showTtsInput': false,
    });
    HomePage.initialCardsForTesting = sampleCards();
    HomePage.injectedStartupDelayForTesting = null;
    HomePage.forceStartupErrorForTesting = false;
  });

  tearDown(() {
    HomePage.initialCardsForTesting = null;
  });

  testWidgets('Landscape Hide Bar expands cards, swipe & handle restore it',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    final hideBarBtn = find.byKey(const ValueKey('landscape_nav_hide_bar'));
    final orientationBtn =
        find.byKey(const ValueKey('landscape_nav_orientation'));
    expect(orientationBtn, findsOneWidget);
    expect(hideBarBtn, findsOneWidget);
    expect(
      tester.getTopLeft(hideBarBtn).dy,
      greaterThan(tester.getTopLeft(orientationBtn).dy),
    );

    final gridFinder = find.byType(GridView);
    final initialGridWidth = tester.getSize(gridFinder).width;

    // Hide the sidebar
    await tester.ensureVisible(hideBarBtn);
    await tester.pumpAndSettle();
    await tester.tap(hideBarBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('landscape_edge_reveal_zone')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);
    final expandedGridWidth = tester.getSize(gridFinder).width;
    expect(expandedGridWidth, greaterThan(initialGridWidth + 60));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('landscapeSidebarHidden'), isTrue);

    // Vertical scroll on grid must not accidentally reveal the sidebar
    await tester.drag(gridFinder, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Accidental swipe inward from right edge must NOT reveal sidebar
    await tester.drag(
      find.byKey(const ValueKey('landscape_edge_reveal_zone')),
      const Offset(-60, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Normal tap on handle must NOT reveal sidebar
    await tester.tap(find.byKey(const ValueKey('landscape_edge_reveal_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Short hold (< 700ms) released early must NOT reveal sidebar
    final handleCenter = tester
        .getCenter(find.byKey(const ValueKey('landscape_edge_reveal_handle')));
    final shortHold = await tester.startGesture(handleCenter);
    await tester.pump(const Duration(milliseconds: 250));
    await shortHold.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Deliberate completed long press (>= 700ms) restores sidebar
    final longHold = await tester.startGesture(handleCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    await longHold.up();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsNothing);
    expect(tester.getSize(gridFinder).width, closeTo(initialGridWidth, 1.0));
    expect(prefs.getBool('landscapeSidebarHidden'), isFalse);
  });

  testWidgets('Works in Pinned Mode without bypassing protected controls',
      (tester) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Pin the board
    await tester.tap(find.byKey(const ValueKey('landscape_nav_pin')));
    await tester.pumpAndSettle();

    // Orientation is hidden when pinned, but Hide Bar remains available
    expect(find.byKey(const ValueKey('landscape_nav_orientation')), findsNothing);
    expect(find.byKey(const ValueKey('landscape_nav_hide_bar')), findsOneWidget);

    final hideBarBtn = find.byKey(const ValueKey('landscape_nav_hide_bar'));
    await tester.ensureVisible(hideBarBtn);
    await tester.pumpAndSettle();
    await tester.tap(hideBarBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Normal tap while pinned must NOT reveal sidebar
    await tester.tap(find.byKey(const ValueKey('landscape_edge_reveal_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsOneWidget);

    // Deliberate long press reveals sidebar even while pinned
    final pinnedHandleCenter = tester
        .getCenter(find.byKey(const ValueKey('landscape_edge_reveal_handle')));
    final pinnedHold = await tester.startGesture(pinnedHandleCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    await pinnedHold.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsNothing);
    // Pin remains active and Orientation remains protected
    expect(find.byKey(const ValueKey('landscape_nav_orientation')), findsNothing);
  });

  testWidgets('Portrait mode omits Hide Bar and edge handle', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('landscape_nav_hide_bar')), findsNothing);
    expect(find.byKey(const ValueKey('landscape_edge_reveal_handle')),
        findsNothing);
    expect(
        find.byKey(const ValueKey('landscape_edge_reveal_zone')), findsNothing);
  });
}
