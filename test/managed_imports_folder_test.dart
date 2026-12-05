import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/widgets/import_package_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempRoot;
  late Directory docsDir;
  late Directory exportDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('aac_imports_folder_test_');
    docsDir = Directory('${tempRoot.path}/docs')..createSync(recursive: true);
    exportDir = Directory('${tempRoot.path}/exports')..createSync(recursive: true);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory' ||
          call.method == 'getTemporaryDirectory') {
        return docsDir.path;
      }
      return docsDir.path;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('Standalone single-card imports create and reuse one managed Imports folder across languages', () async {
    final activeCards = <AACCard>[
      AACCard(
        id: 'user_imports_folder',
        label: 'Imports',
        category: 'General',
        colorValue: 0xFF9E9E9E,
        type: 'folder',
      ),
    ];
    final visible = <String, Set<String>>{
      '__root__': {'user_imports_folder'},
      'user_imports_folder': {},
    };

    // 1. Export & stage first standalone card ("Hello") using an internal-looking filename
    final helloCard = AACCard(
      id: 'src_hello',
      label: 'Hello',
      labelSinhala: 'හෙලෝ',
      labelTamil: 'வணக்கம்',
      category: 'Social',
      colorValue: 0xFF4CAF50,
    );
    final res1 = await CardPackageService.exportCardsToFile(
      itemsToExport: [helloCard],
      outputDir: exportDir,
      packageName: 'Hello',
    );
    final stagedCopy1 = File('${tempRoot.path}/nearby_pkg_1796393811940.zip');
    await res1.packageFile.copy(stagedCopy1.path);

    final preview1 = await CardPackageService.stageAndInspectPackage(
      sourceFile: stagedCopy1,
      currentCards: activeCards,
    );
    expect(preview1.isSingleStandaloneCard, isTrue);
    expect(preview1.packageName, 'Hello');

    final commit1 = await CardPackageService.commitStagedImport(
      preview: preview1,
      activeCards: activeCards,
      visibleCardIdsByParent: visible,
      destinationMode: ImportDestinationMode.managedImports,
    );
    expect(commit1.createdWrapperFolderId, CardPackageService.managedImportsFolderId);
    expect(activeCards.length, 2); // Unrelated user folder untouched + 1 managed Imports
    final managed = activeCards.firstWhere(
      (c) => c.id == CardPackageService.managedImportsFolderId,
    );
    expect(managed.subCards.length, 1);
    expect(managed.subCards.first.label, 'Hello');
    // Unrelated user-created folder named "Imports" was NOT hijacked
    expect(activeCards.firstWhere((c) => c.id == 'user_imports_folder').subCards, isEmpty);

    // 2. Rename managed folder & import second standalone card ("Water") -> reuses same folder
    managed.label = 'My Imported Words';
    final waterCard = AACCard(
      id: 'src_water',
      label: 'Water',
      category: 'Needs',
      colorValue: 0xFF2196F3,
    );
    final res2 = await CardPackageService.exportCardsToFile(
      itemsToExport: [waterCard],
      outputDir: exportDir,
      packageName: 'Water',
    );
    final preview2 = await CardPackageService.stageAndInspectPackage(
      sourceFile: res2.packageFile,
      currentCards: activeCards,
    );
    await CardPackageService.commitStagedImport(
      preview: preview2,
      activeCards: activeCards,
      visibleCardIdsByParent: visible,
      destinationMode: ImportDestinationMode.managedImports,
    );
    expect(activeCards.length, 2);
    expect(managed.subCards.length, 2);
    expect(managed.subCards.map((c) => c.label), ['Hello', 'Water']);

    // 3. Re-import Hello with importAsCopy -> unique ID, placed directly in Imports
    final preview3 = await CardPackageService.stageAndInspectPackage(
      sourceFile: stagedCopy1,
      currentCards: activeCards,
    );
    await CardPackageService.commitStagedImport(
      preview: preview3,
      activeCards: activeCards,
      visibleCardIdsByParent: visible,
      destinationMode: ImportDestinationMode.managedImports,
      duplicatePolicy: DuplicatePolicy.importAsCopy,
    );
    expect(managed.subCards.length, 3);
    final ids = managed.subCards.map((c) => c.id).toSet();
    expect(ids.length, 3);
  });

  test('Actual folder card preserves hierarchy and does not flatten into Imports', () async {
    final activeCards = <AACCard>[];
    final visible = <String, Set<String>>{'__root__': {}};

    final folder = AACCard(
      id: 'src_feelings',
      label: 'Feelings',
      category: 'Feelings',
      colorValue: 0xFFE91E63,
      type: 'folder',
      subCards: [
        AACCard(
          id: 'src_happy',
          label: 'Happy',
          category: 'Feelings',
          colorValue: 0xFFFFC107,
        ),
      ],
    );
    final res = await CardPackageService.exportCardsToFile(
      itemsToExport: [folder],
      outputDir: exportDir,
      packageName: 'Feelings',
    );
    final preview = await CardPackageService.stageAndInspectPackage(
      sourceFile: res.packageFile,
      currentCards: activeCards,
    );
    expect(preview.isSingleStandaloneCard, isFalse);
    expect(preview.rootCards.first.isFolder, isTrue);

    await CardPackageService.commitStagedImport(
      preview: preview,
      activeCards: activeCards,
      visibleCardIdsByParent: visible,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    expect(activeCards.length, 1);
    expect(activeCards.first.isFolder, isTrue);
    expect(activeCards.first.label, 'Feelings');
    expect(activeCards.first.subCards.length, 1);
    expect(activeCards.first.subCards.first.label, 'Happy');
  });

  test('sanitizeUserFacingPackageName hides internal staging filenames', () {
    expect(
      CardPackageService.sanitizeUserFacingPackageName('nearby_pkg_1796393811940.zip'),
      'Imported Cards',
    );
    expect(
      CardPackageService.sanitizeUserFacingPackageName('import_13749e48-8438-48c4-8754-abcdef123456.zip'),
      'Imported Cards',
    );
    expect(
      CardPackageService.sanitizeUserFacingPackageName('DOC-20261204-WA0111.zip'),
      'Imported Cards',
    );
    expect(
      CardPackageService.sanitizeUserFacingPackageName('Morning_Greetings.sacc'),
      'Morning Greetings',
    );
  });

  testWidgets('ImportPackageDialog defaults single standalone card to localized Imports and keeps other options', (tester) async {
    final helloCard = AACCard(
      id: 'ui_hello',
      label: 'Hello',
      category: 'Social',
      colorValue: 0xFF4CAF50,
    );
    final preview = await tester.runAsync(() async {
      final res = await CardPackageService.exportCardsToFile(
        itemsToExport: [helloCard],
        outputDir: exportDir,
        packageName: 'Hello',
      );
      return CardPackageService.stageAndInspectPackage(
        sourceFile: res.packageFile,
        currentCards: const [],
      );
    });
    expect(preview, isNotNull);

    ImportPackageDecision? decision;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                decision = await ImportPackageDialog.show(
                  context,
                  preview: preview!,
                  currentCards: const [],
                  language: 'English',
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Imports'), findsOneWidget);
    expect(find.byKey(const ValueKey('import_pkg_choose_dest_btn')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import_pkg_choose_dest_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Keep imported cards together'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Separate Imported Folder'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_pkg_confirm_btn')));
    await tester.pumpAndSettle();

    expect(decision?.destinationMode, ImportDestinationMode.managedImports);
    await tester.runAsync(() => preview!.disposeStaging());
  });
}
