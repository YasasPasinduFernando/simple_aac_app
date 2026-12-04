import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/card_search_page.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/services/card_search_service.dart';
import 'package:simple_aac_app/services/personalize_service.dart';
import 'package:simple_aac_app/services/tutorial_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<AACCard> sampleCards() => [
        AACCard(
          id: 'c_sad',
          label: 'Sad',
          labelSinhala: 'දුකයි',
          labelTamil: 'சோகம்',
          category: 'Feelings',
          colorValue: Colors.lightBlue.value,
        ),
        AACCard(
          id: 'c_happy',
          label: 'Happy',
          labelSinhala: 'සතුටුයි',
          labelTamil: 'மகிழ்ச்சி',
          category: 'Feelings',
          colorValue: Colors.amber.value,
        ),
        AACCard(
          id: 'c_water',
          label: 'Water',
          labelSinhala: 'වතුර',
          labelTamil: 'தண்ணீர்',
          category: 'Drinks',
          colorValue: Colors.cyan.value,
        ),
        AACCard(
          id: 'c_sad_copy',
          label: 'Sad',
          labelSinhala: 'දුකයි',
          labelTamil: 'சோகம்',
          category: 'Custom',
          colorValue: Colors.indigo.value,
        ),
        AACCard(
          id: 'c_missing_trans',
          label: 'Apple',
          category: 'Food',
          colorValue: Colors.red.value,
        ),
      ];

  group('CardSearchService — Multilingual, Unicode & Ranking', () {
    test('cross-language search works regardless of boardLanguage', () {
      final cards = sampleCards();

      final enWithSi = CardSearchService.searchCards(
        allCards: cards,
        query: 'දුක',
        boardLanguage: 'en',
      );
      expect(enWithSi.map((r) => r.card.id), containsAll(['c_sad', 'c_sad_copy']));
      expect(enWithSi.first.matchedAlternateText, 'දුකයි');

      final siWithEn = CardSearchService.searchCards(
        allCards: cards,
        query: 'sad',
        boardLanguage: 'si',
      );
      expect(siWithEn.first.card.getLabel('si'), 'දුකයි');
      expect(siWithEn.first.matchedAlternateText, 'Sad');

      final taWithEn = CardSearchService.searchCards(
        allCards: cards,
        query: 'sad',
        boardLanguage: 'ta',
      );
      expect(taWithEn.first.card.getLabel('ta'), 'சோகம்');

      final enWithTa = CardSearchService.searchCards(
        allCards: cards,
        query: 'தண்ணீர்',
        boardLanguage: 'en',
      );
      expect(enWithTa.single.card.id, 'c_water');

      final taWithSi = CardSearchService.searchCards(
        allCards: cards,
        query: 'වතුර',
        boardLanguage: 'ta',
      );
      expect(taWithSi.single.card.id, 'c_water');
    });

    test('handles partial, multi-word, missing translations, and regex metacharacters',
        () {
      final cards = sampleCards();

      expect(
        CardSearchService.searchCards(
          allCards: cards,
          query: 'HAP',
          boardLanguage: 'en',
        ).single.card.id,
        'c_happy',
      );

      expect(
        CardSearchService.searchCards(
          allCards: cards,
          query: 'feelings sad',
          boardLanguage: 'en',
        ).map((r) => r.card.id),
        contains('c_sad'),
      );

      expect(
        CardSearchService.searchCards(
          allCards: cards,
          query: 'apple',
          boardLanguage: 'si',
        ).single.card.id,
        'c_missing_trans',
      );

      for (final evil in ['[', '(', '*', '+', '?', r'\', '.*+?[]()']) {
        final res = CardSearchService.searchCards(
          allCards: cards,
          query: evil,
          boardLanguage: 'en',
        );
        expect(res, isEmpty);
      }
    });

    test('ranks exact > prefix > substring and keeps legitimate duplicates', () {
      final cards = [
        AACCard(
          id: 'sub',
          label: 'Unhappy',
          category: 'Feelings',
          colorValue: Colors.grey.value,
        ),
        AACCard(
          id: 'prefix',
          label: 'Happy Day',
          category: 'Feelings',
          colorValue: Colors.grey.value,
        ),
        AACCard(
          id: 'exact_1',
          label: 'Happy',
          category: 'Feelings',
          colorValue: Colors.grey.value,
        ),
        AACCard(
          id: 'exact_2',
          label: 'Happy',
          category: 'Custom',
          colorValue: Colors.grey.value,
        ),
      ];
      final res = CardSearchService.searchCards(
        allCards: cards,
        query: 'happy',
        boardLanguage: 'en',
      );
      expect(
        res.map((r) => r.card.id).toList(),
        ['exact_1', 'exact_2', 'prefix', 'sub'],
      );
    });
  });

  group('CardSearchPage — Lifecycle, Keyboard & Entry Points', () {
    testWidgets('opens and closes repeatedly with landscape keyboard without assertion',
        (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AACCard? spoken;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MediaQuery(
                          data: const MediaQueryData(
                            size: Size(800, 360),
                            viewInsets: EdgeInsets.only(bottom: 180),
                          ),
                          child: CardSearchPage(
                            allCards: sampleCards(),
                            boardLanguage: 'en',
                            gridColumns: 2,
                            onSpeakCard: (c) async {
                              spoken = c;
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.byType(ListView), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('card_search_text_field')),
          'දුක',
        );
        await tester.pumpAndSettle();
        expect(find.text('2 cards found'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('search_result_0_c_sad')));
        await tester.pumpAndSettle();
        expect(spoken?.id, 'c_sad');

        await tester.tap(find.byKey(const ValueKey('card_search_clear_btn')));
        await tester.pumpAndSettle();

        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings drawer exposes Search Cards entry in portrait',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        PersonalizeService.prefPersonalizeCompleted: true,
        TutorialService.prefCompleted: true,
      });
      HomePage.initialCardsForTesting = sampleCards();
      addTearDown(() => HomePage.initialCardsForTesting = null);

      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pumpAndSettle();

      // Portrait toolbar has no extra search button
      expect(find.byIcon(Icons.search_rounded), findsNothing);

      // Open Settings drawer and tap Search Cards
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();

      final drawerSearch =
          find.byKey(const ValueKey('drawer_search_cards_item'));
      await tester.scrollUntilVisible(
        drawerSearch,
        300,
        scrollable: find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(drawerSearch);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('card_search_text_field')), findsOneWidget);
    });
  });
}
