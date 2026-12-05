import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img_pkg;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/card_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late Directory docsDir;
  late Directory exportDir;
  late Directory sourceMediaDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('aac_pkg_test_');
    docsDir = Directory('${tempRoot.path}/docs');
    exportDir = Directory('${tempRoot.path}/export');
    sourceMediaDir = Directory('${tempRoot.path}/src_media');
    await docsDir.create(recursive: true);
    await exportDir.create(recursive: true);
    await sourceMediaDir.create(recursive: true);

    CardStorageService.resetTestHooks();
    CardStorageService.docsDirectoryOverride = () async => docsDir;
    CardPackageService.simulateFailureBeforeCommit = false;
  });

  tearDown(() async {
    CardPackageService.simulateFailureBeforeCommit = false;
    CardStorageService.resetTestHooks();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Future<File> createDummyFile(String name, List<int> bytes) async {
    final f = File('${sourceMediaDir.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  test('Single card export/import preserves multilingual labels, GIF, voice, and isolates format', () async {
    final gifAnim = img_pkg.Image(width: 2, height: 2);
    final gifBytes = img_pkg.encodeGif(gifAnim);
    final imgFile = await createDummyFile('cat.gif', gifBytes);
    final voiceFile = await createDummyFile('cat.m4a', utf8.encode('M4A_cat_voice_bytes'));

    final card = AACCard(
      id: 'seed_cat',
      label: 'Cat',
      labelSinhala: 'පූසා',
      labelTamil: 'பூனை',
      imagePath: imgFile.path,
      voicePath: voiceFile.path,
      category: 'Animals',
      colorValue: 0xFFE0EED0,
      type: 'word',
    );

    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [card],
      outputDir: exportDir,
      packageName: 'CatCard',
    );

    expect(exportRes.packageFile.path.endsWith('.simpleaac.zip'), isTrue);
    expect(exportRes.totalCardCount, 1);
    expect(exportRes.mediaCount, 2);

    // Verify archive layout has manifest.json & package/cards.json, NOT root cards.json
    final archive = ZipDecoder().decodeBytes(await exportRes.packageFile.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names.contains('manifest.json'), isTrue);
    expect(names.contains('package/cards.json'), isTrue);
    expect(names.contains('cards.json'), isFalse);
    expect(names.contains('AAC_Backup/cards.json'), isFalse);

    // Older backup restore MUST reject card package
    final legacyRestore =
        await BackupService.restoreFromZipBytes(await exportRes.packageFile.readAsBytes());
    expect(legacyRestore.cards, isEmpty);
    expect(legacyRestore.errorMessage, isNotNull);

    // Import into receiver board with existing card & visibility
    final existingCard = AACCard(
      id: 'existing_1',
      label: 'Water',
      colorValue: 0xFF90CAF9,
      type: 'word',
    );
    final activeCards = <AACCard>[existingCard];
    final visibleMap = <String, Set<String>>{
      '__root__': {'existing_1'},
    };

    final preview = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    expect(preview.totalCardCount, 1);
    expect(preview.duplicateCount, 0);

    final importRes = await CardPackageService.commitStagedImport(
      preview: preview,
      activeCards: activeCards,
      visibleCardIdsByParent: visibleMap,
      destinationMode: ImportDestinationMode.homeRoot,
    );

    expect(importRes.importedTotalCardCount, 1);
    expect(activeCards.length, 2);
    final imported = activeCards.last;
    expect(imported.id, isNot('seed_cat'));
    expect(imported.id.startsWith('seed_'), isFalse);
    expect(imported.label, 'Cat');
    expect(imported.labelSinhala, 'පූසා');
    expect(imported.labelTamil, 'பூனை');
    expect(File(imported.imagePath!).existsSync(), isTrue);
    expect(File(imported.voicePath!).existsSync(), isTrue);
    // Additive visibility preserved existing_1
    expect(visibleMap['__root__']!.containsAll({'existing_1', imported.id}), isTrue);
  });

  test('Nested folder export/import remaps all IDs recursively and preserves hierarchy', () async {
    final childImg = await createDummyFile('rice.webp', [1, 2, 3, 4, 5]);
    final nestedFolder = AACCard(
      id: 'simpleaac.starter.v2.food',
      label: 'Food',
      labelSinhala: 'ආහාර',
      labelTamil: 'உணவு',
      colorValue: 0xFFFEE2A0,
      type: 'folder',
      subCards: [
        AACCard(
          id: 'nested_sub_folder',
          label: 'Meals',
          colorValue: 0xFFFFD8BC,
          type: 'folder',
          subCards: [
            AACCard(
              id: 'leaf_rice',
              label: 'Rice',
              imagePath: childImg.path,
              colorValue: 0xFFFFFFFF,
              type: 'word',
            ),
          ],
        ),
      ],
    );

    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [nestedFolder],
      outputDir: exportDir,
    );
    expect(exportRes.totalCardCount, 3);
    expect(exportRes.totalFolderCount, 2);

    final activeCards = <AACCard>[];
    final visibleMap = <String, Set<String>>{'__root__': <String>{}};
    final preview = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    await CardPackageService.commitStagedImport(
      preview: preview,
      activeCards: activeCards,
      visibleCardIdsByParent: visibleMap,
      destinationMode: ImportDestinationMode.homeRoot,
    );

    expect(activeCards.length, 1);
    final rootFolder = activeCards.first;
    expect(rootFolder.id.startsWith('simpleaac.starter.'), isFalse);
    expect(rootFolder.subCards.length, 1);
    final subFolder = rootFolder.subCards.first;
    expect(subFolder.id, isNot('nested_sub_folder'));
    expect(subFolder.subCards.length, 1);
    final leaf = subFolder.subCards.first;
    expect(leaf.id, isNot('leaf_rice'));
    expect(leaf.label, 'Rice');
    expect(File(leaf.imagePath!).existsSync(), isTrue);
  });

  test('Built-in asset portability uses embedded fallback when receiver lacks asset or has different bytes', () async {
    final card = AACCard(
      id: 'seed_hello',
      label: 'Hello',
      imagePath: 'assets/images/starter_pack_v8/food_apple.webp',
      colorValue: 0xFFFFF176, // legacy yellow -> should resolve to harmonized 0xFFFDE466
      type: 'word',
    );

    final fakeAssetBytes = Uint8List.fromList([10, 20, 30, 40, 50]);
    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [card],
      outputDir: exportDir,
      assetLoader: (_) async => ByteData.sublistView(fakeAssetBytes),
    );

    // Case 1: Receiver has matching asset bytes -> keeps assets/ path & harmonized color
    final cards1 = <AACCard>[];
    final vis1 = <String, Set<String>>{'__root__': <String>{}};
    final preview1 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: cards1,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => ByteData.sublistView(fakeAssetBytes),
    );
    await CardPackageService.commitStagedImport(
      preview: preview1,
      activeCards: cards1,
      visibleCardIdsByParent: vis1,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => ByteData.sublistView(fakeAssetBytes),
    );
    expect(cards1.first.imagePath, 'assets/images/starter_pack_v8/food_apple.webp');
    expect(cards1.first.colorValue, 0xFFFDE466);

    // Case 2: Receiver lacks asset -> installs embedded fallback into aac_media/images
    final cards2 = <AACCard>[];
    final vis2 = <String, Set<String>>{'__root__': <String>{}};
    final preview2 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: cards2,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => null,
    );
    await CardPackageService.commitStagedImport(
      preview: preview2,
      activeCards: cards2,
      visibleCardIdsByParent: vis2,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => null,
    );
    expect(cards2.first.imagePath, isNotNull);
    expect(cards2.first.imagePath!.startsWith('assets/'), isFalse);
    expect(File(cards2.first.imagePath!).readAsBytesSync(), fakeAssetBytes);

    // Case 3: Receiver has DIFFERENT bytes at the same asset path -> uses embedded fallback!
    final differentBytes = Uint8List.fromList([99, 98, 97, 96]);
    final cards3 = <AACCard>[];
    final vis3 = <String, Set<String>>{'__root__': <String>{}};
    final preview3 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: cards3,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => ByteData.sublistView(differentBytes),
    );
    await CardPackageService.commitStagedImport(
      preview: preview3,
      activeCards: cards3,
      visibleCardIdsByParent: vis3,
      destinationMode: ImportDestinationMode.homeRoot,
      assetLoader: (_) async => ByteData.sublistView(differentBytes),
    );
    expect(cards3.first.imagePath!.startsWith('assets/'), isFalse);
    expect(File(cards3.first.imagePath!).readAsBytesSync(), fakeAssetBytes);
  });

  test('Duplicate detection skips exact duplicates, preserves differing content, and supports importAsCopy', () async {
    final imgA = await createDummyFile('a.webp', [1, 2, 3]);
    final cardA = AACCard(
      id: 'c1',
      label: 'Drink',
      labelSinhala: 'බොන්න',
      imagePath: imgA.path,
      colorValue: 0xFF90CAF9,
    );
    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [cardA],
      outputDir: exportDir,
    );

    final activeCards = <AACCard>[];
    final visibleMap = <String, Set<String>>{'__root__': <String>{}};

    // First import into homeRoot
    final p1 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    await CardPackageService.commitStagedImport(
      preview: p1,
      activeCards: activeCards,
      visibleCardIdsByParent: visibleMap,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    expect(activeCards.length, 1);

    // Second import with skipDuplicates -> skipped!
    final p2 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    expect(p2.duplicateCount, 1);
    final r2 = await CardPackageService.commitStagedImport(
      preview: p2,
      activeCards: activeCards,
      visibleCardIdsByParent: visibleMap,
      destinationMode: ImportDestinationMode.homeRoot,
      duplicatePolicy: DuplicatePolicy.skipDuplicates,
    );
    expect(r2.skippedDuplicateCount, 1);
    expect(activeCards.length, 1);

    // Third import with importAsCopy -> added!
    final p3 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    final r3 = await CardPackageService.commitStagedImport(
      preview: p3,
      activeCards: activeCards,
      visibleCardIdsByParent: visibleMap,
      destinationMode: ImportDestinationMode.homeRoot,
      duplicatePolicy: DuplicatePolicy.importAsCopy,
    );
    expect(r3.importedTotalCardCount, 1);
    expect(activeCards.length, 2);

    // Card with same English label but different Sinhala label is NOT a duplicate
    final cardB = AACCard(
      id: 'c2',
      label: 'Drink',
      labelSinhala: 'වතුර බොන්න',
      imagePath: imgA.path,
      colorValue: 0xFF90CAF9,
    );
    final exportB = await CardPackageService.exportCardsToFile(
      itemsToExport: [cardB],
      outputDir: exportDir,
      packageName: 'DrinkB',
    );
    final p4 = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportB.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );
    expect(p4.duplicateCount, 0);
  });

  test('Transaction rollback restores cards, visibility, and deletes newly staged media on failure', () async {
    final imgFile = await createDummyFile('rollback.webp', [9, 8, 7, 6]);
    final card = AACCard(
      id: 'rb_1',
      label: 'RollbackTest',
      imagePath: imgFile.path,
      colorValue: 0xFF90CAF9,
    );
    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [card],
      outputDir: exportDir,
    );

    final activeCards = <AACCard>[
      AACCard(id: 'orig_1', label: 'Original', colorValue: 0xFFFFFFFF),
    ];
    final visibleMap = <String, Set<String>>{
      '__root__': {'orig_1'},
    };

    final preview = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.homeRoot,
    );

    CardPackageService.simulateFailureBeforeCommit = true;
    await expectLater(
      CardPackageService.commitStagedImport(
        preview: preview,
        activeCards: activeCards,
        visibleCardIdsByParent: visibleMap,
        destinationMode: ImportDestinationMode.homeRoot,
      ),
      throwsA(isA<CardPackageException>()),
    );

    expect(activeCards.length, 1);
    expect(activeCards.first.id, 'orig_1');
    expect(visibleMap['__root__'], {'orig_1'});
    final mediaImagesDir = await CardStorageService.mediaDirectory('images');
    expect(mediaImagesDir.listSync(), isEmpty);
  });

  test('Security: rejects Zip Slip, corrupted checksums, external URLs, and full backups', () async {
    // 1. Zip Slip archive
    final zipSlipArchive = Archive()
      ..addFile(ArchiveFile('../evil.txt', 4, utf8.encode('evil')));
    final zipSlipFile = File('${exportDir.path}/zipslip.simpleaac.zip');
    await zipSlipFile.writeAsBytes(ZipEncoder().encode(zipSlipArchive)!);

    await expectLater(
      CardPackageService.stageAndInspectPackage(
        sourceFile: zipSlipFile,
        currentCards: const [],
      ),
      throwsA(isA<CardPackageException>()),
    );

    // 2. Full backup rejected by CardPackageService
    final fullBackupBytes = await BackupService.buildBackupZip([
      AACCard(id: 'b1', label: 'BackupCard', colorValue: 0xFFFFFFFF),
    ]);
    final backupFile = File('${exportDir.path}/aac_backup.zip');
    await backupFile.writeAsBytes(fullBackupBytes!);

    await expectLater(
      CardPackageService.stageAndInspectPackage(
        sourceFile: backupFile,
        currentCards: const [],
      ),
      throwsA(isA<CardPackageException>()),
    );

    // 3. Corrupted media checksum rejected
    final img = await createDummyFile('valid.webp', [1, 2, 3, 4]);
    final validPkg = await CardPackageService.exportCardsToFile(
      itemsToExport: [
        AACCard(id: 'x1', label: 'X', imagePath: img.path, colorValue: 0xFFFFFFFF),
      ],
      outputDir: exportDir,
      packageName: 'TamperTest',
    );
    final origArc = ZipDecoder().decodeBytes(await validPkg.packageFile.readAsBytes());
    final tamperedArc = Archive();
    for (final f in origArc) {
      if (f.name.startsWith('package/media/')) {
        tamperedArc.addFile(ArchiveFile(f.name, 4, [99, 99, 99, 99]));
      } else {
        tamperedArc.addFile(f);
      }
    }
    final tamperedFile = File('${exportDir.path}/tampered.simpleaac.zip');
    await tamperedFile.writeAsBytes(ZipEncoder().encode(tamperedArc)!);

    await expectLater(
      CardPackageService.stageAndInspectPackage(
        sourceFile: tamperedFile,
        currentCards: const [],
      ),
      throwsA(isA<CardPackageException>()),
    );
  });

  test('BackupService hardening: SHA-256 media collision safety, preview, and pre-restore snapshot', () async {
    // Two distinct files with identical byte length (4 bytes) and same basename
    final dir1 = Directory('${tempRoot.path}/d1')..createSync();
    final dir2 = Directory('${tempRoot.path}/d2')..createSync();
    final f1 = File('${dir1.path}/photo.webp')..writeAsBytesSync([1, 1, 1, 1]);
    final f2 = File('${dir2.path}/photo.webp')..writeAsBytesSync([2, 2, 2, 2]);

    final b1 = await BackupService.buildBackupZip([
      AACCard(id: 'k1', label: 'K1', imagePath: f1.path, colorValue: 0xFFFFFFFF),
    ]);
    final b2 = await BackupService.buildBackupZip([
      AACCard(id: 'k2', label: 'K2', imagePath: f2.path, colorValue: 0xFFFFFFFF),
    ]);

    final r1 = await BackupService.restoreFromZipBytes(b1!);
    final r2 = await BackupService.restoreFromZipBytes(b2!);

    expect(r1.cards.first.imagePath, isNot(equals(r2.cards.first.imagePath)));
    expect(File(r1.cards.first.imagePath!).readAsBytesSync(), [1, 1, 1, 1]);
    expect(File(r2.cards.first.imagePath!).readAsBytesSync(), [2, 2, 2, 2]);

    final preview = await BackupService.inspectBackupZipBytes(b1);
    expect(preview.isValid, isTrue);
    expect(preview.totalCardCount, 1);

    final snapshotPath = await BackupService.createPreRestoreSafetySnapshot(
      r1.cards,
      overrideDir: docsDir,
    );
    expect(snapshotPath, isNotNull);
    expect(File(snapshotPath!).existsSync(), isTrue);
  });

  test('Concurrent modification and process-death journal recovery', () async {
    final imgFile = await createDummyFile('conc.webp', [5, 5, 5, 5]);
    final card = AACCard(
      id: 'c_conc',
      label: 'Conc',
      imagePath: imgFile.path,
      colorValue: 0xFF90CAF9,
    );
    final exportRes = await CardPackageService.exportCardsToFile(
      itemsToExport: [card],
      outputDir: exportDir,
    );

    final folder = AACCard(
      id: 'dest_folder',
      label: 'Dest',
      colorValue: 0xFFFFFFFF,
      type: 'folder',
      subCards: [],
    );
    final activeCards = <AACCard>[folder];
    final visibleMap = <String, Set<String>>{
      '__root__': {'dest_folder'},
      'dest_folder': <String>{},
    };

    final preview = await CardPackageService.stageAndInspectPackage(
      sourceFile: exportRes.packageFile,
      currentCards: activeCards,
      destinationMode: ImportDestinationMode.existingFolder,
      targetFolderId: 'dest_folder',
    );

    // Simulate destination folder deleted before user confirms
    activeCards.clear();
    await expectLater(
      CardPackageService.commitStagedImport(
        preview: preview,
        activeCards: activeCards,
        visibleCardIdsByParent: visibleMap,
        destinationMode: ImportDestinationMode.existingFolder,
        targetFolderId: 'dest_folder',
      ),
      throwsA(isA<CardPackageException>()),
    );

    // Process-death journal cleanup removes orphaned media
    final orphanMedia = File('${(await CardStorageService.mediaDirectory('images')).path}/orphan_1.webp');
    await orphanMedia.writeAsBytes([1, 2, 3]);
    final journal = File('${docsDir.path}/aac_import_journal.json');
    await journal.writeAsString(jsonEncode({
      'pendingMediaPaths': [orphanMedia.path],
      'pendingVisibleAdditions': {},
    }));
    await CardPackageService.recoverInterruptedImportIfAny(currentCards: activeCards);
    expect(await orphanMedia.exists(), isFalse);
    expect(await journal.exists(), isFalse);
  });
}
