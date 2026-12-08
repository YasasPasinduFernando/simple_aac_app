import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/card_search_page.dart';
import 'package:simple_aac_app/services/app_localization_service.dart';
import 'package:simple_aac_app/services/card_search_service.dart';
import 'package:simple_aac_app/utils/card_search_strings.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocalization.setForTesting(appLanguage: 'en', boardLanguage: 'en');
  });

  group('Independent App & Board Language Preferences', () {
    test('Supports all 9 combinations and persists independently across restart',
        () async {
      for (final appLang in AppLocalization.supportedLanguages) {
        for (final boardLang in AppLocalization.supportedLanguages) {
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          await AppLocalization.setAppLanguage(appLang, providedPrefs: prefs);
          await AppLocalization.setBoardLanguage(boardLang, providedPrefs: prefs);

          // Simulate restart by resetting in-memory notifiers and calling init()
          AppLocalization.setForTesting(appLanguage: 'en', boardLanguage: 'en');
          await AppLocalization.init(prefs);

          expect(AppLocalization.appLanguage, appLang);
          expect(AppLocalization.boardLanguage, boardLang);
        }
      }
    });

    test('Upgrade migration preserves existing Board Language and defaults App Language to en',
        () async {
      SharedPreferences.setMockInitialValues({'language': 'ta'});
      final prefs = await SharedPreferences.getInstance();

      await AppLocalization.init(prefs);
      expect(AppLocalization.appLanguage, 'en');
      expect(AppLocalization.boardLanguage, 'ta');
      // Idempotent second call
      await AppLocalization.init(prefs);
      expect(AppLocalization.appLanguage, 'en');
      expect(AppLocalization.boardLanguage, 'ta');
    });

    test('Invalid or missing locale values fall back safely to en', () async {
      SharedPreferences.setMockInitialValues({
        'app_language': 'fr',
        'language': 'xx',
      });
      final prefs = await SharedPreferences.getInstance();
      await AppLocalization.init(prefs);
      expect(AppLocalization.appLanguage, 'en');
      expect(AppLocalization.boardLanguage, 'en');
    });

    testWidgets(
        'HomeDrawer displays distinct App Language and Board Language rows with native script',
        (tester) async {
      AppLocalization.setForTesting(appLanguage: 'si', boardLanguage: 'ta');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeDrawer(
              selectedCategory: 'All',
              currentLanguageLabel: 'Tamil',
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
              onShowAppLanguage: () {},
              onShowGrid: () {},
              onShowVisibleCount: () {},
              onBackup: () {},
              onRestore: () {},
              onResetSettings: () {},
              onShowAbout: () {},
              languageCode: 'ta',
              appLanguage: 'si',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('drawer_app_language_item')),
        300,
      );
      expect(find.byKey(const ValueKey('drawer_app_language_item')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('drawer_board_language_item')),
          findsOneWidget);
      expect(find.text('App එකේ භාෂාව'), findsOneWidget);
      expect(find.text('Board එකේ භාෂාව'), findsOneWidget);
      expect(find.text('සිංහල'), findsOneWidget);
      expect(find.text('தமிழ்'), findsOneWidget);
    });
  });

  group('Card Label & Voice Preservation', () {
    test('Single-language and multilingual cards preserve labels and voicePath across all combinations',
        () {
      final enOnly = AACCard(
        id: 'c_en',
        label: 'Water',
        category: 'Food',
        colorValue: 0xFF0288D1,
        voicePath: '/tmp/water_si.m4a',
      );
      final siOnly = AACCard(
        id: 'c_si',
        label: '',
        labelSinhala: 'වතුර',
        category: 'Food',
        colorValue: 0xFF0288D1,
        voicePath: '/tmp/wathura.m4a',
      );
      final taOnly = AACCard(
        id: 'c_ta',
        label: '',
        labelTamil: 'தண்ணீர்',
        category: 'Food',
        colorValue: 0xFF0288D1,
      );
      final full = AACCard(
        id: 'c_full',
        label: 'Happy',
        labelSinhala: 'සතුටුයි',
        labelTamil: 'மகிழ்ச்சி',
        category: 'Feelings',
        colorValue: 0xFF0288D1,
        voicePath: '/tmp/happy.m4a',
      );

      for (final appLang in AppLocalization.supportedLanguages) {
        AppLocalization.setForTesting(appLanguage: appLang);
        for (final boardLang in AppLocalization.supportedLanguages) {
          // Single-language cards never return empty string
          expect(enOnly.getLabel(boardLang), 'Water');
          expect(siOnly.getLabel(boardLang), 'වතුර');
          expect(taOnly.getLabel(boardLang), 'தண்ணீர்');
          // Full card follows boardLanguage, never appLanguage
          expect(
            full.getLabel(boardLang),
            switch (boardLang) {
              'si' => 'සතුටුයි',
              'ta' => 'மகிழ்ச்சி',
              _ => 'Happy',
            },
          );
          // Recorded voice path is never modified or cleared
          expect(enOnly.voicePath, '/tmp/water_si.m4a');
          expect(siOnly.voicePath, '/tmp/wathura.m4a');
          expect(full.voicePath, '/tmp/happy.m4a');
        }
      }
    });
  });

  group('Localization Catalogue Completeness & Parity', () {
    test('All semantic keys exist in en, si, ta with matching placeholders', () {
      final placeholderRegex = RegExp(r'\{[a-zA-Z0-9_]+\}');
      for (final key in AppStrings.allKeys) {
        final enRaw = AppStrings.rawTemplate(key, 'en')!;
        final enPlaceholders =
            placeholderRegex.allMatches(enRaw).map((m) => m.group(0)!).toSet();

        for (final locale in AppLocalization.supportedLanguages) {
          expect(AppStrings.hasKeyInLocale(key, locale), isTrue,
              reason: 'Missing key "$key" in locale "$locale"');
          final raw = AppStrings.rawTemplate(key, locale)!;
          expect(raw.trim(), isNotEmpty,
              reason: 'Empty translation for "$key" in "$locale"');
          final localePlaceholders =
              placeholderRegex.allMatches(raw).map((m) => m.group(0)!).toSet();
          expect(localePlaceholders, enPlaceholders,
              reason: 'Placeholder mismatch for "$key" in "$locale"');
          expect(AppStrings.of(locale).t(key, {'count': '2', 'version': '2.0.1', 'card': 'A', 'dest': 'B', 'seconds': '30'}),
              isNot(equals(key)));
        }
      }
    });

    testWidgets('CardSearchPage uses appLanguage for UI chrome and boardLanguage for cards & search',
        (tester) async {
      final cards = [
        AACCard(
          id: '1',
          label: 'Water',
          labelSinhala: 'වතුර',
          labelTamil: 'தண்ணீர்',
          category: 'Food',
          colorValue: 0xFF0288D1,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: CardSearchPage(
            allCards: cards,
            boardLanguage: 'si',
            appLanguage: 'ta',
            gridColumns: 2,
            onSpeakCard: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // UI chrome follows appLanguage ('ta')
      expect(find.text(const CardSearchStrings('ta').title), findsOneWidget);
      // Card label follows boardLanguage ('si')
      expect(find.text('වතුර'), findsOneWidget);
      // Multilingual search still matches English/Tamil/Sinhala regardless of appLanguage
      final searchMatches = CardSearchService.searchCards(
        allCards: cards,
        query: 'water',
        boardLanguage: 'si',
      );
      expect(searchMatches, hasLength(1));
    });
  });
}
