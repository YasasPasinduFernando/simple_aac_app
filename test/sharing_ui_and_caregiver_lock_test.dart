import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/card_storage_service.dart';
import 'package:simple_aac_app/services/caregiver_lock_service.dart';
import 'package:simple_aac_app/widgets/card_editor_dialog.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';
import 'package:simple_aac_app/widgets/import_package_dialog.dart';
import 'package:simple_aac_app/widgets/share_package_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late Directory docsDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CaregiverLockService.resetForTesting();
    await CaregiverLockService.instance.init();

    tempRoot = await Directory.systemTemp.createTemp('aac_ui_share_test_');
    docsDir = Directory('${tempRoot.path}/docs')..createSync(recursive: true);
    CardStorageService.resetTestHooks();
    CardStorageService.docsDirectoryOverride = () async => docsDir;
  });

  tearDown(() async {
    CardStorageService.resetTestHooks();
    CaregiverLockService.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  testWidgets('CardEditorDialog shows Share Card for words and Share Folder for folders', (tester) async {
    final wordCard = AACCard(
      id: 'w1',
      label: 'Water',
      colorValue: 0xFF90CAF9,
      type: 'word',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardEditorDialog(
            card: wordCard,
            isNew: false,
            categories: const ['General'],
            audioPlayer: AudioPlayer(),
            language: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('card_editor_share_btn')), findsOneWidget);
    expect(find.text('Share Card'), findsOneWidget);

    final folderCard = AACCard(
      id: 'f1',
      label: 'Food',
      colorValue: 0xFFFEE2A0,
      type: 'folder',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardEditorDialog(
            card: folderCard,
            isNew: false,
            categories: const ['General'],
            audioPlayer: AudioPlayer(),
            language: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Share Folder'), findsOneWidget);
  });

  testWidgets('HomeDrawer preserves Export Backup & Import Restore and adds Import Shared Cards', (tester) async {
    bool tappedImportShared = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeDrawer(
            onClose: () {},
            selectedCategory: 'All',
            currentLanguageLabel: 'English',
            gridColumns: 2,
            visibleCardsLabel: 'All',
            isEditMode: false,
            showTtsInput: true,
            orientationLabel: 'Portrait',
            fullScreen: false,
            headerColor: const Color(0xFF0267C1),
            headerTextColor: Colors.white,
            hideTtsText: false,
            useImageOverlayLabel: true,
            applyTextColorToCards: false,
            isDarkMode: false,
            isColorBlindMode: false,
            primaryColorSwatch: const Color(0xFF0267C1),
            textColorSwatch: const Color(0xFF111827),
            backgroundColorSwatch: const Color(0xFFFFF9E6),
            cardTextColorSwatch: const Color(0xFF111827),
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
            onPickCardTextColor: () {},
            onShowTtsBarSize: () {},
            onToggleFullScreen: () {},
            onShowLanguage: () {},
            onShowGrid: () {},
            onShowVisibleCount: () {},
            onBackup: () {},
            onRestore: () {},
            onImportSharedCards: () {
              tappedImportShared = true;
            },
            onResetSettings: () {},
            onShowAbout: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Export Backup'),
      120,
      scrollable: scrollable,
    );
    expect(find.text('Export Backup'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Import Restore'),
      120,
      scrollable: scrollable,
    );
    expect(find.text('Import Restore'), findsOneWidget);
    final importTile = find.byKey(const ValueKey('drawer_import_shared_cards_item'));
    await tester.scrollUntilVisible(
      importTile,
      120,
      scrollable: scrollable,
    );
    expect(importTile, findsOneWidget);
    await tester.tap(importTile);
    await tester.pump();
    expect(tappedImportShared, isTrue);
  });

  testWidgets('SharePackageDialog & ImportPackageDialog render in Light and Dark modes', (tester) async {
    final card = AACCard(
      id: 'c_share_1',
      label: 'Apple',
      labelSinhala: 'ඇපල්',
      labelTamil: 'ஆப்பிள்',
      colorValue: 0xFFFEE2A0,
      type: 'word',
    );
    final pkgDir = Directory('${tempRoot.path}/pkg')..createSync();
    final exported = await tester.runAsync(
      () => CardPackageService.exportCardsToFile(
        itemsToExport: [card],
        outputDir: pkgDir,
      ),
    );
    expect(exported, isNotNull);

    // Light Mode SharePackageDialog
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: Scaffold(
          body: SharePackageDialog(
            card: card,
            language: 'en',
            outputDirOverride: pkgDir,
          ),
        ),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Share Card'), findsOneWidget);
    expect(find.textContaining('personal photos and recorded voices'), findsOneWidget);
    expect(find.byKey(const ValueKey('share_pkg_share_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('share_pkg_save_file_btn')), findsOneWidget);

    // Dark Mode ImportPackageDialog
    final preview = await tester.runAsync(
      () => CardPackageService.stageAndInspectPackage(
        sourceFile: exported!.packageFile,
        currentCards: const [],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: ImportPackageDialog(
            preview: preview!,
            currentCards: const [],
            language: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Import Shared Cards'), findsOneWidget);
    expect(find.byKey(const ValueKey('import_pkg_choose_dest_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('import_pkg_confirm_btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import_pkg_choose_dest_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Separate Imported Folder'), findsOneWidget);
    await tester.runAsync(() => preview.disposeStaging());
  });

  testWidgets('CaregiverLockService requires PIN authentication when enabled', (tester) async {
    await CaregiverLockService.instance.setEnabled(true);
    await CaregiverLockService.instance.setFallbackPin('5678');

    bool? authResult;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                authResult = await CaregiverLockService.instance.authenticate(
                  ctx,
                  title: 'Import Shared Cards',
                  reason: 'Confirm phone lock to import shared cards',
                );
              },
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Import Shared Cards'), findsOneWidget);

    for (final digit in ['5', '6', '7', '8']) {
      await tester.tap(find.byKey(ValueKey('caregiver_key_$digit')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('caregiver_pin_submit_btn')));
    await tester.pumpAndSettle();
    expect(authResult, isTrue);
  });
}
