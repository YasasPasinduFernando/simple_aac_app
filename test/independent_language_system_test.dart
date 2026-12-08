import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/card_search_page.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/pages/recycle_bin_page.dart';
import 'package:simple_aac_app/services/app_localization_service.dart';
import 'package:simple_aac_app/services/card_search_service.dart';
import 'package:simple_aac_app/services/card_storage_service.dart';
import 'package:simple_aac_app/services/network_policy_service.dart';
import 'package:simple_aac_app/utils/animated_media_helper.dart';
import 'package:simple_aac_app/utils/card_search_strings.dart';
import 'package:simple_aac_app/widgets/color_vision_dialog.dart';
import 'package:simple_aac_app/widgets/edit_mode_bar.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';
import 'package:simple_aac_app/widgets/personalize_setup_dialog.dart';
import 'package:simple_aac_app/widgets/professional_color_picker_dialog.dart';
import 'package:simple_aac_app/widgets/select_grid_size_dialog.dart';
import 'package:simple_aac_app/widgets/share_package_dialog.dart';
import 'package:simple_aac_app/widgets/smart_image_search_dialog.dart';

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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }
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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }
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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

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
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

        expect(find.text(s.t('colorVision.deficiencyMode')), findsOneWidget);
        expect(find.text(s.t('colorVision.preset.universal.subtitle')),
            findsOneWidget);
      }
    });
  });

  group('Final Follow-up: Edit Mode, Smart Image Search & GIF/Video Recovery',
      () {
    tearDown(() {
      AnimatedMediaHelper.resetTestHooks();
    });

    testWidgets(
        'EditModeBar and SmartImageSearchDialog localize and enable Online Features directly',
        (tester) async {
      await NetworkPolicyService.instance.setOnlineEnabled(false);

      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'en');
        final s = AppStrings.current;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('edit_mode_bar_$lang'),
            home: Scaffold(
              body: EditModeBar(
                baseColor: Colors.blue,
                textColor: Colors.white,
                onCancel: () {},
                onDone: () {},
                onUndo: () {},
                onAdd: () {},
              ),
            ),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }
        expect(find.text(s.t('editMode.title')), findsOneWidget);

        await NetworkPolicyService.instance.setOnlineEnabled(false);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('smart_search_offline_$lang'),
            home: const Scaffold(
              body: SmartImageSearchDialog(
                initialQuery: '',
                cardId: 'test_card',
                language: 'en',
              ),
            ),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

        expect(find.text(s.t('smartSearch.offlineTitle')), findsOneWidget);
        expect(find.text(s.t('smartSearch.enableOnlineBtn')), findsOneWidget);

        // Tap direct "Enable Online Features" button inside SmartImageSearchDialog
        await tester.tap(find.text(s.t('smartSearch.enableOnlineBtn')));
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

        expect(NetworkPolicyService.instance.isOnlineEnabled, isTrue);
        expect(find.text(s.t('smartSearch.searchBtn')), findsOneWidget);
      }
    });

    testWidgets(
        'AnimatedMediaHelper recovers cleanly from repeated cancel/reject cycles without getting stuck',
        (tester) async {
      AppLocalization.setForTesting(appLanguage: 'si', boardLanguage: 'en');
      final s = AppStrings.current;

      final tempDir = Directory.systemTemp.createTempSync('gif_recover_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final fakeJpgRenamedAsGif = File('${tempDir.path}/not_a_gif.gif')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
      final realJpg = File('${tempDir.path}/photo.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);

      int callCount = 0;
      AnimatedMediaHelper.gifFilePickerOverride = () async {
        callCount++;
        if (callCount == 1) return null; // User cancelled picker
        if (callCount == 2) return realJpg.path; // Non-GIF extension
        return fakeJpgRenamedAsGif.path; // Invalid GIF header
      };
      AnimatedMediaHelper.videoPickerOverride = (source, {maxDuration}) async => null;

      final statusLog = <String?>[];
      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                hostContext = ctx;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Cycle 1: Cancel from Add GIF menu -> must not lock
      final future1 = AnimatedMediaHelper.pickOrCreateAnimatedGif(
        hostContext,
        cardId: 'c1',
        onStatusChanged: statusLog.add,
      );
      await tester.pumpAndSettle();
      expect(find.text(s.t('gif.menu.title')), findsOneWidget);
      await tester.tap(find.text(s.t('common.cancel')));
      await tester.pumpAndSettle();
      expect(await future1, isNull);

      // Cycle 2: Choose Existing GIF -> cancel file picker -> must not lock
      final future2 = AnimatedMediaHelper.pickOrCreateAnimatedGif(
        hostContext,
        cardId: 'c1',
        onStatusChanged: statusLog.add,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.t('gif.chooseGif.title')));
      await tester.pumpAndSettle();
      expect(await future2, isNull);

      // Cycle 3: Choose Existing GIF -> non-GIF extension -> rejected cleanly
      final future3 = AnimatedMediaHelper.pickOrCreateAnimatedGif(
        hostContext,
        cardId: 'c1',
        onStatusChanged: statusLog.add,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.t('gif.chooseGif.title')));
      await tester.pumpAndSettle();
      expect(await future3, isNull);
      expect(find.text(s.t('gif.error.unsupportedFile')), findsOneWidget);

      // Cycle 4: Choose Existing GIF -> fake .gif header -> rejected cleanly & menu still opens!
      final future4 = AnimatedMediaHelper.pickOrCreateAnimatedGif(
        hostContext,
        cardId: 'c1',
        onStatusChanged: statusLog.add,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.t('gif.chooseGif.title')));
      await tester.pumpAndSettle();
      expect(await future4, isNull);
      expect(find.text(s.t('gif.error.invalidGif')), findsOneWidget);

      // Cycle 5: Choose Video -> cancel video picker -> still opens cleanly!
      final future5 = AnimatedMediaHelper.pickOrCreateAnimatedGif(
        hostContext,
        cardId: 'c1',
        onStatusChanged: statusLog.add,
      );
      await tester.pumpAndSettle();
      expect(find.text(s.t('gif.menu.title')), findsOneWidget);
      await tester.tap(find.text(s.t('gif.chooseVideo.title')));
      await tester.pumpAndSettle();
      expect(await future5, isNull);
      expect(statusLog.last, isNull);
    });

    testWidgets(
        'Duplicate Card & Share Card dialogs localize in Sinhala and Tamil with natural mixed wording',
        (tester) async {
      final tempOutDir = Directory.systemTemp.createTempSync('share_loc_test_');
      addTearDown(() {
        if (tempOutDir.existsSync()) tempOutDir.deleteSync(recursive: true);
      });
      final sampleCard = AACCard(
        id: 'happy_test',
        label: 'Happy',
        labelSinhala: 'සතුටුයි',
        labelTamil: 'மகிழ்ச்சி',
        colorValue: 0xFFFFF59D,
      );

      for (final lang in ['si', 'ta']) {
        AppLocalization.setForTesting(appLanguage: lang, boardLanguage: 'si');
        final s = AppStrings.current;

        // Verify duplicate.* and sharePkg.* keys resolve cleanly in si & ta
        expect(s.t('duplicate.title'), isNot(equals('Duplicate Card?')));
        expect(s.t('duplicate.originalUnchanged'),
            isNot(equals('Original card stays unchanged.')));
        expect(s.t('duplicate.addedBeside'),
            isNot(equals('A new card will be added beside it.')));
        expect(s.t('sharePkg.shareCard'), isNot(equals('Share Card')));
        expect(s.t('sharePkg.shareFolder'), isNot(equals('Share Folder')));
        expect(s.t('sharePkg.privacyWarning'),
            isNot(contains('intended caregiver')));

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('share_pkg_$lang'),
            home: Scaffold(
              body: SharePackageDialog(
                card: sampleCard,
                language: 'si',
                outputDirOverride: tempOutDir,
              ),
            ),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text(s.t('sharePkg.privacyWarning')).evaluate().isNotEmpty) {
            break;
          }
        }

        expect(find.text(s.t('sharePkg.shareCard')), findsOneWidget);
        expect(find.text('සතුටුයි'), findsOneWidget);
        expect(find.text(s.t('sharePkg.privacyWarning')), findsOneWidget);
        expect(find.text(s.t('sharePkg.shareOtherApps')), findsOneWidget);
        expect(find.text(s.t('sharePkg.saveAsFile')), findsOneWidget);
      }
    });

    testWidgets(
        'Global Text Colour applies to HomeDrawer header and Card Text Colour applies to actual board cards (overlay ON & OFF)',
        (tester) async {
      const redColor = Color(0xFFD50000);
      AppLocalization.setForTesting(appLanguage: 'si', boardLanguage: 'en');
      final s = AppStrings.current;

      // 1. Verify HomeDrawer header respects headerTextColor and omits redundant Custom Card Text Colour switch
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeDrawer(
              onClose: () {},
              selectedCategory: 'all',
              currentLanguageLabel: 'English',
              speechStatusLabel: 'Ready',
              gridColumns: 2,
              visibleCardsLabel: 'All cards',
              isEditMode: false,
              showTtsInput: true,
              hideTtsText: false,
              orientationLabel: 'Portrait',
              fullScreen: false,
              headerColor: Colors.orange,
              headerTextColor: redColor,
              isCaregiverLockEnabled: false,
              caregiverLockSubtitle: 'Off',
              onToggleCaregiverLock: (_) {},
              onManageCaregiverLock: () {},
              openSettingsFullScreen: false,
              onToggleOpenSettingsFullScreen: (_) {},
              showCardLabels: true,
              onToggleShowCardLabels: () {},
              useImageOverlayLabel: true,
              applyTextColorToCards: true,
              isDarkMode: false,
              isColorBlindMode: false,
              primaryColorSwatch: Colors.orange,
              textColorSwatch: redColor,
              backgroundColorSwatch: Colors.white,
              isOnlineEnabled: false,
              onToggleOnline: (_) {},
              onToggleDarkMode: (_) {},
              onChangeColorBlindMode: (_) {},
              onOpenColorBlindSettings: () {},
              onSelectCategory: () {},
              onAddCategory: () {},
              onToggleEdit: () {},
              onToggleTtsInput: () {},
              onToggleTtsText: () {},
              onToggleCardImageLabel: () {},
              onToggleApplyTextColorToCards: () {},
              onToggleFullScreen: () {},
              onShowGrid: () {},
              onShowVisibleCount: () {},
              onShowLanguage: () {},
              onShowAppLanguage: () {},
              onPickPrimaryColor: () {},
              onPickTextColor: () {},
              onPickBackgroundColor: () {},
              onShowTtsBarSize: () {},
              onShowCardTextSize: () {},
              onChangeOrientation: () {},
              onBackup: () {},
              onRestore: () {},
              onShowFeatureTips: () {},
              onOpenRecycleBin: () {},
              onResetSettings: () {},
              onShowAbout: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final settingsTitle = tester.widget<Text>(find.text('Settings'));
      expect(settingsTitle.style?.color, equals(redColor));
      expect(find.text(s.t('settings.customCardTextColor')), findsNothing);

      // 2. Verify actual board cards render with red cardTextColor when overlay is ON and OFF
      final tempDir = Directory.systemTemp.createTempSync('card_color_test_');
      final testImg = File('${tempDir.path}/card_sample.png')
        ..writeAsBytesSync(Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00,
          0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
          0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
          0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
          0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4,
          0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60,
          0x82,
        ]));
      final prevAudio = AudioplayersPlatformInterface.instance;
      AudioplayersPlatformInterface.instance = _FakeAudioplayerPlatform();
      CardStorageService.docsDirectoryOverride = () async => tempDir;
      HomePage.enableTtsInit = false;
      HomePage.enableTutorialInit = false;
      HomePage.initialCardsForTesting = [
        AACCard(
          id: 'hello_color_test',
          label: 'Hello',
          labelSinhala: 'හෙලෝ',
          labelTamil: 'வணக்கம்',
          colorValue: 0xFFFFF59D,
          imagePath: testImg.path,
        ),
      ];
      addTearDown(() {
        AudioplayersPlatformInterface.instance = prevAudio;
        CardStorageService.resetTestHooks();
        HomePage.initialCardsForTesting = null;
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      for (final overlay in [true, false]) {
        SharedPreferences.setMockInitialValues({
          'app_language': 'si',
          'aac_language': 'en',
          'applyTextColorToCards': true,
          'cardTextColor': redColor.value,
          'useImageOverlayLabel': overlay,
          'onboardingCompleted': true,
        });
        await NetworkPolicyService.instance.init();
        await AppLocalization.init();
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('board_card_color_$overlay'),
            home: const HomePage(),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text('Hello').evaluate().isNotEmpty) break;
        }
        expect(find.text('Hello'), findsWidgets);
        final cardLabelWidget = tester.widget<Text>(find.text('Hello').first);
        expect(cardLabelWidget.style?.color, equals(redColor));
      }
    });
  });
}

class _FakeAudioplayerPlatform extends AudioplayersPlatformInterface {
  @override
  Stream<AudioEvent> getEventStream(String playerId) => const Stream.empty();
  @override
  Future<void> create(String playerId) async {}
  @override
  Future<void> dispose(String playerId) async {}
  @override
  Future<void> pause(String playerId) async {}
  @override
  Future<void> release(String playerId) async {}
  @override
  Future<void> resume(String playerId) async {}
  @override
  Future<void> seek(String playerId, Duration position) async {}
  @override
  Future<void> setAudioContext(String playerId, AudioContext context) async {}
  @override
  Future<void> setBalance(String playerId, double balance) async {}
  @override
  Future<void> setPlaybackRate(String playerId, double playbackRate) async {}
  @override
  Future<void> setPlayerMode(String playerId, PlayerMode playerMode) async {}
  @override
  Future<void> setReleaseMode(String playerId, ReleaseMode releaseMode) async {}
  @override
  Future<void> setSourceBytes(String playerId, Uint8List bytes,
      {String? mimeType}) async {}
  @override
  Future<void> setSourceUrl(String playerId, String url,
      {bool? isLocal}) async {}
  @override
  Future<void> setVolume(String playerId, double volume) async {}
  @override
  Future<void> stop(String playerId) async {}
  @override
  Future<void> emitError(String playerId, String code, String message) async {}
  @override
  Future<void> emitLog(String playerId, String message) async {}
  @override
  Future<int?> getCurrentPosition(String playerId) async => 0;
  @override
  Future<int?> getDuration(String playerId) async => 0;
}
