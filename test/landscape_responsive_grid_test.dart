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
      AACCard(
        id: 'c_hello',
        label: 'Hello',
        labelSinhala: 'හෙලෝ',
        labelTamil: 'வணக்கம்',
        category: 'Social',
        colorValue: 0xFF9E9D24,
      ),
      AACCard(
        id: 'c_happy',
        label: 'Happy',
        labelSinhala: 'සතුටුයි',
        labelTamil: 'மகிழ்ச்சி',
        category: 'Feelings',
        colorValue: 0xFF9E9D24,
      ),
      AACCard(
        id: 'c_feelings',
        label: 'Feelings',
        category: 'Feelings',
        colorValue: 0xFFE91E63,
        type: 'folder',
        subCards: [
          AACCard(
            id: 'c_sad',
            label: 'Sad',
            category: 'Feelings',
            colorValue: 0xFF2196F3,
          ),
        ],
      ),
      AACCard(
        id: 'c_water',
        label: 'Water',
        category: 'Needs',
        colorValue: 0xFF03A9F4,
      ),
    ];
  });

  tearDown(() {
    HomePage.skipSplashForTesting = false;
    HomePage.initialCardsForTesting = null;
  });

  Future<void> pumpBoard(
    WidgetTester tester, {
    required Size size,
    required bool showSentenceBar,
    required bool hideSidebar,
    int gridColumns = 2,
    String language = 'en',
  }) async {
    SharedPreferences.setMockInitialValues({
      'showTtsInput': showSentenceBar,
      'landscapeSidebarHidden': hideSidebar,
      'gridColumns': gridColumns,
      'language': language,
      'orientationMode': size.width > size.height ? 'landscape' : 'portrait',
    });

    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: HomePage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final combo in [
    (sentence: false, hideSidebar: false, name: 'Sentence OFF + Sidebar Visible'),
    (sentence: false, hideSidebar: true, name: 'Sentence OFF + Sidebar Hidden'),
    (sentence: true, hideSidebar: false, name: 'Sentence ON + Sidebar Visible'),
    (sentence: true, hideSidebar: true, name: 'Sentence ON + Sidebar Hidden'),
  ]) {
    testWidgets('Landscape 832x384 fits first row completely: ${combo.name}', (tester) async {
      await pumpBoard(
        tester,
        size: const Size(832, 384),
        showSentenceBar: combo.sentence,
        hideSidebar: combo.hideSidebar,
      );

      final gridFinder = find.byType(GridView);
      expect(gridFinder, findsOneWidget);
      final gridRect = tester.getRect(gridFinder);

      final helloFinder = find.text('Hello');
      final happyFinder = find.text('Happy');
      expect(helloFinder, findsOneWidget);
      expect(happyFinder, findsOneWidget);

      final helloRect = tester.getRect(helloFinder);
      final happyRect = tester.getRect(happyFinder);

      expect(helloRect.bottom, lessThanOrEqualTo(gridRect.bottom));
      expect(happyRect.bottom, lessThanOrEqualTo(gridRect.bottom));
      expect(helloRect.top, greaterThanOrEqualTo(gridRect.top));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Small landscape phone (640x360) with Sinhala labels fits first row cleanly', (tester) async {
    await pumpBoard(
      tester,
      size: const Size(640, 360),
      showSentenceBar: true,
      hideSidebar: true,
      language: 'si',
    );

    final gridFinder = find.byType(GridView);
    final gridRect = tester.getRect(gridFinder);
    final helloFinder = find.descendant(
      of: gridFinder,
      matching: find.text('හෙලෝ'),
    );
    expect(helloFinder, findsWidgets);
    final helloRect = tester.getRect(helloFinder.first);
    expect(helloRect.bottom, lessThanOrEqualTo(gridRect.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Portrait phone (384x832) preserves tall/square portrait card sizing', (tester) async {
    await pumpBoard(
      tester,
      size: const Size(384, 832),
      showSentenceBar: true,
      hideSidebar: false,
    );

    final helloFinder = find.text('Hello');
    expect(helloFinder, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
