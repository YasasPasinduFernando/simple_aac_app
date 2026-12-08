import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/card_search_page.dart';
import 'package:simple_aac_app/pages/recycle_bin_page.dart';
import 'package:simple_aac_app/services/app_localization_service.dart';
import 'package:simple_aac_app/services/card_search_service.dart';
import 'package:simple_aac_app/utils/card_search_strings.dart';
import 'package:simple_aac_app/widgets/color_vision_dialog.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';
import 'package:simple_aac_app/widgets/personalize_setup_dialog.dart';
import 'package:simple_aac_app/widgets/professional_color_picker_dialog.dart';
import 'package:simple_aac_app/widgets/select_grid_size_dialog.dart';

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
          expect(
              AppStrings.of(locale).t(key, {
                'count': '2',
                'version': '2.0.1',
                'card': 'A',
                'dest': 'B',
                'seconds': '30',
                'engine': 'Google',
                'locale': 'en-US',
                'percent': '100',
              }),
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

  group('PersonalizeSetupDialog & Remaining Dialog Localization', () {
    testWidgets(
        'PersonalizeSetupDialog separates Board Language and App Language independently',
        (tester) async {
      PersonalizeSetupResult? capturedResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  capturedResult = await PersonalizeSetupDialog.show(
                    ctx,
                    initialLanguage: 'en',
                    initialAppLanguage: 'en',
                    isFirstLaunch: false,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Renamed Board Language header + compact App Language selector visible
      expect(find.text('Select AAC Board Language'), findsOneWidget);
      expect(find.text('App Language'), findsOneWidget);
      expect(find.byKey(const Key('personalize_app_lang_si')), findsOneWidget);
      expect(find.byKey(const Key('personalize_app_lang_ta')), findsOneWidget);

      // Select Sinhala App Language -> UI previews Sinhala immediately while Board stays English
      await tester.tap(find.byKey(const Key('personalize_app_lang_si')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.of('si').t('personalize.title')), findsOneWidget);
      expect(find.text('Hello'), findsOneWidget);

      // Select Tamil Board Language -> Live preview switches to Tamil while App UI stays Sinhala
      await tester.tap(find.text('தமிழ்').first);
      await tester.pumpAndSettle();
      expect(find.text('வணக்கம்'), findsOneWidget);
      expect(find.text(AppStrings.of('si').t('personalize.title')), findsOneWidget);

      // Tap Continue -> returns both languages independently
      final continueBtn = find.text(AppStrings.of('si').t('common.continue'));
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(capturedResult, isNotNull);
      expect(capturedResult!.appLanguage, 'si');
      expect(capturedResult!.language, 'ta');
    });

    testWidgets('PersonalizeSetupDialog Use Defaults resets both languages to English',
        (tester) async {
      PersonalizeSetupResult? capturedResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  capturedResult = await PersonalizeSetupDialog.show(
                    ctx,
                    initialLanguage: 'si',
                    initialAppLanguage: 'ta',
                    isFirstLaunch: false,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final defaultsBtn = find.text(AppStrings.of('ta').t('personalize.useDefaults'));
      await tester.ensureVisible(defaultsBtn);
      await tester.tap(defaultsBtn);
      await tester.pumpAndSettle();

      expect(capturedResult, isNotNull);
      expect(capturedResult!.language, 'en');
      expect(capturedResult!.appLanguage, 'en');
    });

    testWidgets('ColorVisionDialog and RecycleBinPage localize in Sinhala and Tamil',
        (tester) async {
      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'en');
        final s = AppStrings.of(lang);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('drawer_test_$lang'),
            home: Scaffold(
              body: ColorVisionDialog(
                initialColorBlind: false,
                initialType: 'universal',
                initialBorderWidth: 2.5,
                initialBorderColor: 'auto',
                initialBoldText: true,
                initialFilterImages: true,
                isDarkMode: false,
                onApply: (_, __, ___, ____, _____, ______) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(s.t('colorVision.title')), findsOneWidget);
        expect(find.text(s.t('common.apply')), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: RecycleBinPage(
              activeCards: [],
              currentLanguage: 'en',
              themePrimary: Color(0xFF0277BD),
              themeText: Colors.black,
              initialEntriesForTesting: [],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(s.t('recycle.title')), findsOneWidget);
        expect(find.text(s.t('recycle.empty')), findsOneWidget);
      }
    });

    testWidgets('HomeDrawer renders Sinhala and Tamil section headers and items',
        (tester) async {
      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'en');
        final s = AppStrings.of(lang);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('drawer_test_$lang'),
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
                onShowOfflineSpeech: () {},
                languageCode: 'en',
                appLanguage: lang,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(s.t('settings.section.connectivity')), findsOneWidget);
        expect(find.text(s.t('settings.section.commSpeech')), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(s.t('speech.title')),
          200,
        );
        expect(find.text(s.t('speech.title')), findsOneWidget);
      }
    });

    test('Unicode integrity: all Sinhala and Tamil strings use valid codepoints and combining sequences',
        () {
      final invalidTamilCluster = RegExp(r'[\x00-\x7f][\u0BBE-\u0BCD\u0BD7]');
      final invalidSinhalaCluster = RegExp(r'[\x00-\x7f][\u0DCA-\u0DDF\u0DF2-\u0DF3]');
      final doubleVirama = RegExp(r'[\u0BCD\u0DCA]{2,}');

      for (final key in AppStrings.allKeys) {
        for (final locale in AppLocalization.supportedLanguages) {
          final raw = AppStrings.rawTemplate(key, locale)!;
          expect(raw.contains('\uFFFD'), isFalse,
              reason: 'Replacement char U+FFFD in $locale/$key');
          expect(invalidTamilCluster.hasMatch(raw), isFalse,
              reason: 'Orphaned Tamil combining mark in $locale/$key: $raw');
          expect(invalidSinhalaCluster.hasMatch(raw), isFalse,
              reason: 'Orphaned Sinhala combining mark in $locale/$key: $raw');
          expect(doubleVirama.hasMatch(raw), isFalse,
              reason: 'Double virama in $locale/$key: $raw');

          for (final rune in raw.runes) {
            if (rune < 128) continue;
            final isAllowedPunct = rune == 0x00B7 ||
                rune == 0x2013 ||
                rune == 0x2014 ||
                rune == 0x2018 ||
                rune == 0x2019 ||
                rune == 0x201C ||
                rune == 0x201D ||
                rune == 0x2022 ||
                rune == 0x2026 ||
                rune == 0x2192 ||
                rune == 0x200C ||
                rune == 0x200D;
            final isSinhala = rune >= 0x0D80 && rune <= 0x0DFF;
            final isTamil = rune >= 0x0B80 && rune <= 0x0BFF;
            expect(isAllowedPunct || isSinhala || isTamil, isTrue,
                reason:
                    'Unexpected codepoint U+${rune.toRadixString(16)} in $locale/$key');
          }
        }
      }
    });

    testWidgets(
        'SelectGridSizeDialog localizes in Sinhala and Tamil with compact single-line action buttons',
        (tester) async {
      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'en');
        final s = AppStrings.of(lang);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('grid_dialog_test_$lang'),
            home: Scaffold(
              body: SelectGridSizeDialog(
                currentColumns: 2,
                cards: const [],
                currentLanguage: 'en',
                cardTextScale: 1.0,
                cardTextColor: 0xFF000000,
                onApply: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(s.t('grid.columnsPerRow')), findsOneWidget);
        expect(
            find.text(s.t('grid.selectedColumnsPlural', {'count': '2'})),
            findsOneWidget);
        expect(find.text(s.t('grid.swipeHint')), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Reset'), findsOneWidget);
        expect(find.text('Apply'), findsOneWidget);
      }
    });

    testWidgets(
        'ProfessionalColorPickerDialog and ColorVisionDialog localize all titles, subtitles and presets in Sinhala and Tamil',
        (tester) async {
      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'en');
        final s = AppStrings.of(lang);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('picker_test_$lang'),
            home: Scaffold(
              body: ProfessionalColorPickerDialog(
                title: s.t('colorPicker.globalText'),
                subtitle: s.t('colorPicker.globalTextSubtitle'),
                initialColor: Colors.white,
                defaultColor: Colors.white,
                previewType: ColorPickerPreviewType.globalTextPreview,
                language: lang,
                onApply: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(s.t('colorPicker.globalText')), findsOneWidget);
        expect(find.text(s.t('colorPicker.globalTextSubtitle')), findsOneWidget);
        expect(find.text(s.t('colorPicker.cardLabelsNotice')), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Reset'), findsOneWidget);
        expect(find.text('Apply'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('vision_test_$lang'),
            home: Scaffold(
              body: ColorVisionDialog(
                initialColorBlind: false,
                initialType: 'universal',
                initialBorderWidth: 2.5,
                initialBorderColor: 'auto',
                initialBoldText: true,
                initialFilterImages: true,
                isDarkMode: false,
                onApply: (_, __, ___, ____, _____, ______) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(s.t('colorVision.deficiencyMode')), findsOneWidget);
        expect(find.text(s.t('colorVision.preset.universal.subtitle')),
            findsOneWidget);
      }
    });
  });
}
