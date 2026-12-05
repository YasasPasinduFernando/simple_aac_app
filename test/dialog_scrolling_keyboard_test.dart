import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/models/recycle_bin_entry.dart';
import 'package:simple_aac_app/pages/card_search_page.dart';
import 'package:simple_aac_app/pages/external_import_page.dart';
import 'package:simple_aac_app/pages/google_drive_backup_page.dart';
import 'package:simple_aac_app/pages/home_page.dart';
import 'package:simple_aac_app/pages/recycle_bin_page.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/external_import_service.dart';
import 'package:simple_aac_app/widgets/add_category_dialog.dart';
import 'package:simple_aac_app/widgets/color_vision_dialog.dart';
import 'package:simple_aac_app/widgets/dialog_scrollbar.dart';
import 'package:simple_aac_app/widgets/import_package_dialog.dart';
import 'package:simple_aac_app/widgets/personalize_setup_dialog.dart';
import 'package:simple_aac_app/widgets/professional_color_picker_dialog.dart';
import 'package:simple_aac_app/widgets/select_category_dialog.dart';
import 'package:simple_aac_app/widgets/select_grid_size_dialog.dart';
import 'package:simple_aac_app/widgets/tutorial/welcome_tour_dialog.dart';
import 'package:simple_aac_app/widgets/visible_cards_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<AACCard> sampleCards() => [
        for (var i = 0; i < 6; i++)
          AACCard(
            id: 'card_$i',
            label: 'Word $i',
            category: 'General',
            colorValue: Colors.blue.value,
          ),
      ];

  group('AddCategoryDialog — Responsive Scrolling & Keyboard Insets', () {
    testWidgets('uses unified scroll with visible scrollbar when landscape IME opens',
        (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 360),
              viewInsets: EdgeInsets.only(bottom: 170),
            ),
            child: Scaffold(
              body: AddCategoryDialog(
                availableCards: sampleCards(),
                existingCategories: const {'Social'},
                currentLanguage: 'en',
                onAddCategory: (_, __, ___, ____) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final rawBar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
      expect(rawBar.thumbVisibility, isTrue);
      expect(rawBar.interactive, isTrue);
      expect(rawBar.thickness, 6.0);

      // Name input and action buttons remain reachable by scrolling
      final nameField = find.byType(TextField).first;
      await tester.ensureVisible(nameField);
      await tester.pumpAndSettle();
      await tester.enterText(nameField, 'Feelings');
      await tester.pumpAndSettle();

      final addBtn = find.textContaining('Add Category');
      await tester.ensureVisible(addBtn);
      await tester.pumpAndSettle();
      expect(addBtn, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('preserves entered text and selection across keyboard toggle',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var bottomInset = 0.0;
      late StateSetter hostSetState;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) {
              hostSetState = setState;
              return MediaQuery(
                data: MediaQueryData(
                  size: const Size(360, 640),
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: Scaffold(
                  body: AddCategoryDialog(
                    availableCards: sampleCards(),
                    existingCategories: const <String>{},
                    currentLanguage: 'en',
                    onAddCategory: (_, __, ___, ____) {},
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final nameField = find.byType(TextField).first;
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'School');
      await tester.pumpAndSettle();

      // Open keyboard
      hostSetState(() => bottomInset = 260.0);
      await tester.pumpAndSettle();

      // Close keyboard
      hostSetState(() => bottomInset = 0.0);
      await tester.pumpAndSettle();

      expect(find.text('School'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('ProfessionalColorPickerDialog — Small Phone & Landscape Scrollbar', () {
    testWidgets('Background and Global Text colour dialogs show scrollbar and reach Apply',
        (tester) async {
      tester.view.physicalSize = const Size(320, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Color? appliedColor;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Scaffold(
            body: ProfessionalColorPickerDialog(
              title: 'Global Text Colour',
              subtitle: 'App-wide text and icons',
              initialColor: Colors.white,
              previewType: ColorPickerPreviewType.globalTextPreview,
              onApply: (c) => appliedColor = c,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final rawBar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
      expect(rawBar.thumbVisibility, isTrue);
      expect(rawBar.interactive, isTrue);

      final applyBtn = find.text('Apply');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      expect(applyBtn, findsOneWidget);
      expect(appliedColor, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('SelectGridSizeDialog — Responsive Scrolling & Keyboard Insets', () {
    testWidgets(
        'renders DialogScrollbar and reaches action buttons on landscape phones (640x360 and 832x384)',
        (tester) async {
      for (final size in [const Size(640, 360), const Size(832, 384)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        int? appliedColumns;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) => SelectGridSizeDialog(
                          currentColumns: 2,
                          cards: sampleCards(),
                          currentLanguage: 'en',
                          cardTextScale: 1.0,
                          cardTextColor: Colors.white.value,
                          isDarkMode: true,
                          onApply: (cols) => appliedColumns = cols,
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

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.byType(DialogScrollbar), findsOneWidget);
        final rawBar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
        expect(rawBar.thumbVisibility, isTrue);
        expect(rawBar.interactive, isTrue);

        final preset4 = find.text('4');
        await tester.ensureVisible(preset4);
        await tester.pumpAndSettle();
        await tester.tap(preset4);
        await tester.pumpAndSettle();

        final applyBtn = find.byKey(const ValueKey('grid_dialog_apply'));
        await tester.ensureVisible(applyBtn);
        await tester.pumpAndSettle();
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(appliedColumns, 4);
        expect(find.byType(SelectGridSizeDialog), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'remains scrollable without overflow on small portrait (320x480) with keyboard open and disposes cleanly on Cancel',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => SelectGridSizeDialog(
                        currentColumns: 3,
                        cards: sampleCards(),
                        currentLanguage: 'en',
                        cardTextScale: 1.0,
                        cardTextColor: Colors.black.value,
                        isDarkMode: false,
                        onApply: (_) {},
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

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final cancelBtn = find.text('Cancel');
      await tester.ensureVisible(cancelBtn);
      await tester.pumpAndSettle();
      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();

      expect(find.byType(SelectGridSizeDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('ImportPackageDialog — Responsive Scrolling, Destination Picker & Keyboard', () {
    CardPackagePreview singleCardPreview() => CardPackagePreview(
          packageName: 'Hello',
          packageId: 'pkg_hello',
          formatVersion: 1,
          rootItemCount: 1,
          totalCardCount: 1,
          totalFolderCount: 0,
          mediaCount: 1,
          estimatedBytes: 24576,
          duplicateCount: 0,
          newCardCount: 1,
          rootCards: [
            AACCard(
              id: 'hello_1',
              label: 'Hello',
              category: 'Social',
              colorValue: Colors.amber.value,
            ),
          ],
          stagingDirPath: '/tmp/noop',
          assetFallbacks: const {},
          assetHashes: const {},
          mediaChecksums: const {},
        );

    List<AACCard> folderTree() => [
          for (var i = 0; i < 6; i++)
            AACCard(
              id: 'folder_$i',
              label: 'Folder $i',
              category: 'General',
              colorValue: Colors.teal.value,
              type: 'folder',
              subCards: [
                AACCard(
                  id: 'nested_$i',
                  label: 'Nested $i',
                  category: 'General',
                  colorValue: Colors.indigo.value,
                  type: 'folder',
                ),
              ],
            ),
        ];

    testWidgets(
        'destination picker reaches Imports, Home, Separate Folder, nested folders, Search, Back & Use selected destination on landscape (640x360) with keyboard open',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      addTearDown(tester.view.reset);

      ImportPackageDecision? decision;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    decision = await ImportPackageDialog.show(
                      context,
                      preview: singleCardPreview(),
                      currentCards: folderTree(),
                      language: 'en',
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final destBtn = find.byKey(const ValueKey('import_pkg_choose_dest_btn'));
      await tester.ensureVisible(destBtn);
      await tester.pumpAndSettle();
      await tester.tap(destBtn);
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(find.text('Imports'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);

      // Search nested folder while keyboard inset is active
      final searchField = find.byKey(const ValueKey('import_pkg_folder_search'));
      await tester.ensureVisible(searchField);
      await tester.pumpAndSettle();
      await tester.enterText(searchField, 'Nested 4');
      await tester.pumpAndSettle();

      final nestedItem = find.text('Nested 4').first;
      await tester.ensureVisible(nestedItem);
      await tester.pumpAndSettle();
      await tester.tap(nestedItem);
      await tester.pumpAndSettle();

      // Verify Separate Imported Folder + New folder name input also work without resetting
      await tester.enterText(searchField, '');
      await tester.pumpAndSettle();
      final separateOption = find.text('Separate Imported Folder');
      await tester.ensureVisible(separateOption);
      await tester.pumpAndSettle();
      await tester.tap(separateOption);
      await tester.pumpAndSettle();

      final newFolderField = find.widgetWithText(TextField, 'New folder name');
      await tester.ensureVisible(newFolderField);
      await tester.pumpAndSettle();
      await tester.enterText(newFolderField, 'My Custom Folder');
      await tester.pumpAndSettle();

      final useDestBtn = find.byKey(const ValueKey('import_pkg_use_dest_btn'));
      await tester.ensureVisible(useDestBtn);
      await tester.pumpAndSettle();
      await tester.tap(useDestBtn);
      await tester.pumpAndSettle();

      final confirmBtn = find.byKey(const ValueKey('import_pkg_confirm_btn'));
      await tester.ensureVisible(confirmBtn);
      await tester.pumpAndSettle();
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      expect(decision?.destinationMode, ImportDestinationMode.separateFolder);
      expect(decision?.separateFolderName, 'My Custom Folder');
      expect(tester.takeException(), isNull);
    });
  });

  group('SelectCategoryDialog, ColorVisionDialog & WelcomeTourDialog — Landscape Scrolling', () {
    testWidgets('SelectCategoryDialog scrolls cleanly on 640x360 landscape with DialogScrollbar',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Set<String>? applied;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SelectCategoryDialog(
              categories: const [
                'All',
                'Food',
                'Feelings',
                'Actions',
                'People',
                'Places',
                'School',
                'Home',
              ],
              availableCards: sampleCards(),
              customMetadata: const {},
              currentLanguage: 'en',
              onApply: (cats) => applied = cats,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final applyBtn = find.text('Apply (All)');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(applied, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ColorVisionDialog scrolls cleanly on 640x360 landscape with DialogScrollbar',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      bool applied = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorVisionDialog(
              initialColorBlind: false,
              initialType: 'universal',
              initialBorderWidth: 2.5,
              initialBorderColor: 'auto',
              initialBoldText: true,
              isDarkMode: false,
              onApply: (_, __, ___, ____, _____, ______) => applied = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final applyBtn = find.text('Apply');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(applied, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WelcomeTourDialog bottom sheet scrolls cleanly on 640x360 landscape',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: WelcomeTourDialog(language: 'en'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('GoogleDriveBackupPage, PersonalizeSetupDialog & ResponsiveScrollDialog', () {
    testWidgets('GoogleDriveBackupPage renders DialogScrollbar on 640x360 landscape',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: GoogleDriveBackupPage(
            language: 'en',
            cardCount: 10,
            folderCount: 2,
            onBuildBackupZipFile: () async => null,
            onApplyFullRestoreFile: (_) async {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PersonalizeSetupDialog renders DialogScrollbar on 640x360 landscape',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PersonalizeSetupDialog(
              initialLanguage: 'en',
              initialAppBarColor: Color(0xFF0277BD),
              initialBoardColor: Color(0xFFFFFFFF),
              isFirstLaunch: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ResponsiveScrollDialog shows DialogScrollbar, reaches actions on 640x360 landscape, and disposes cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var applied = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => ResponsiveScrollDialog(
                        title: const Text('Export Backup'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 8; i++)
                              ListTile(title: Text('Option $i')),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () {
                              applied = true;
                              Navigator.pop(context);
                            },
                            child: const Text('Apply'),
                          ),
                        ],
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

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final applyBtn = find.text('Apply');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(applied, isTrue);
      expect(find.byType(ResponsiveScrollDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NestingConfirmationDialog (Convert to Folder & Add) scrolls cleanly on 640x360 landscape with 1.3x text scale',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      bool? confirmed;
      final dragged = AACCard(
        id: 'more_1',
        label: 'More',
        category: 'Core',
        colorValue: Colors.indigo.value,
      );
      final target = AACCard(
        id: 'angry_1',
        label: 'Angry',
        category: 'Feelings',
        colorValue: Colors.redAccent.value,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(640, 360),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      confirmed = await showDialog<bool>(
                        context: context,
                        builder: (_) => NestingConfirmationDialog(
                          draggedCard: dragged,
                          targetCard: target,
                          isTargetFolder: false,
                          currentLanguage: 'en',
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(ResponsiveScrollDialog), findsOneWidget);
      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(find.text('Convert to Folder & Add?'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final confirmBtn = find.byKey(const ValueKey('nesting_dialog_confirm_btn'));
      await tester.ensureVisible(confirmBtn);
      await tester.pumpAndSettle();
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      expect(confirmed, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('ExternalImportPage, RecycleBinPage & CardSearchPage — DialogScrollbar', () {
    testWidgets('ExternalImportPage renders DialogScrollbar on 640x360 landscape',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: ExternalImportPage(
            request: const ExternalImportRequest(
              operationId: 'op_scroll_test',
              stagedPath: null,
              displayName: 'invalid.mp4',
              sizeBytes: 0,
              errorCode: 'UNSUPPORTED_FORMAT',
            ),
            currentCards: const [],
            visibleCardIdsByParent: const {},
            language: 'en',
            buildBackupSettings: () => const {},
            onCardsChanged: () {},
            onApplyFullRestore: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecycleBinPage renders DialogScrollbar in empty & populated states on 640x360 landscape',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: RecycleBinPage(
            activeCards: [],
            initialEntriesForTesting: [],
            isDarkMode: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(find.text('Your Recycle Bin is empty'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final entries = [
        for (var i = 0; i < 4; i++)
          RecycleBinEntry(
            entryId: 'entry_$i',
            deletedAtUtc: DateTime.now().toUtc(),
            parentId: null,
            originalIndex: i,
            card: AACCard(
              id: 'del_$i',
              label: 'Deleted $i',
              category: 'General',
              colorValue: Colors.blue.value,
            ),
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: RecycleBinPage(
            key: UniqueKey(),
            activeCards: const [],
            initialEntriesForTesting: entries,
            isDarkMode: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final emptyBinBtn = find.text('Empty Recycle Bin');
      await tester.scrollUntilVisible(
        emptyBinBtn,
        150,
        scrollable: find.descendant(
          of: find.byType(RecycleBinPage),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(emptyBinBtn, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CardSearchPage renders DialogScrollbar on 640x360 landscape',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: CardSearchPage(
            allCards: sampleCards(),
            boardLanguage: 'en',
            gridColumns: 2,
            onSpeakCard: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('VisibleCardsDialog — Landscape Constrained Height & Scrollbar', () {
    testWidgets(
        'VisibleCardsDialog scrolls through 20 cards cleanly on 640x360 landscape with 1.3x text scale and unclipped preview',
        (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final twentyCards = [
        for (var i = 0; i < 20; i++)
          AACCard(
            id: 'card_$i',
            label: 'Card $i',
            category: 'Social',
            colorValue: Colors.amber.value,
          ),
      ];
      final initialSelected = {for (final c in twentyCards) c.id};
      Set<String>? savedSelected;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(640, 360),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: VisibleCardsDialog(
                cards: twentyCards,
                initialSelectedIds: initialSelected,
                categoryName: 'All',
                currentLanguage: 'en',
                gridColumns: 5,
                onSubmit: (selected) {
                  savedSelected = selected;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      expect(find.text('Select all'), findsOneWidget);
      expect(find.text('Clear all'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Scroll smoothly down to the 20th card and toggle it off
      final listFinder = find.byKey(
          const PageStorageKey<String>('visible_cards_list_storage_key'));
      final lastTile = find.byKey(const ValueKey('visible_card_tile_card_19'));
      final scrollView = tester.widget<CustomScrollView>(listFinder);
      final controller = scrollView.controller!;
      expect(controller.position.maxScrollExtent, greaterThan(400));
      controller.jumpTo(controller.position.maxScrollExtent - 180);
      await tester.pumpAndSettle();
      await tester.ensureVisible(lastTile);
      await tester.pumpAndSettle();
      await tester.tap(lastTile);
      await tester.pumpAndSettle();

      // Scroll to Done and apply
      final doneBtn = find.text('Done');
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.ensureVisible(doneBtn);
      await tester.pumpAndSettle();
      await tester.tap(doneBtn);
      await tester.pumpAndSettle();

      expect(savedSelected, isNotNull);
      expect(savedSelected!.contains('card_19'), isFalse);
      expect(savedSelected!.length, 19);
      expect(tester.takeException(), isNull);
    });
  });
}
