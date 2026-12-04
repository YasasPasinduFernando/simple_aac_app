import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/card_storage_service.dart';
import 'package:simple_aac_app/services/starter_pack_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('dup_id_repair_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  List<String> collectAllIds(List<AACCard> list) {
    final ids = <String>[];
    void walk(AACCard c) {
      ids.add(c.id);
      for (final sub in c.subCards) {
        walk(sub);
      }
    }

    for (final c in list) {
      walk(c);
    }
    return ids;
  }

  AACCard starterSadCard() => AACCard(
        id: 'simpleaac.starter.v2.feelings.sad',
        label: 'Sad',
        labelSinhala: 'දුකයි',
        labelTamil: 'சோகம்',
        imagePath: 'assets/images/starter_pack_v8/feelings_sad.webp',
        category: 'Feelings',
        colorValue: const Color(0xFFFFE3E7).value,
      );

  group('Collision-safe shared card import', () {
    test('importing default Sad card multiple times keeps every ID unique', () async {
      final board = [StarterPackService.getStarterPackRootClone()];
      final initialIds = collectAllIds(board);
      expect(initialIds.toSet().length, initialIds.length);
      expect(initialIds, contains('simpleaac.starter.v2.feelings.sad'));

      final exported = await CardPackageService.exportCardsToFile(
        itemsToExport: [starterSadCard()],
        outputDir: tempDir,
        packageName: 'Sad',
      );

      final visible = <String, Set<String>>{
        '__root__': board.map((c) => c.id).toSet(),
      };

      // Import copy 1 into homeRoot and copy 2 into separateFolder
      for (final mode in [
        ImportDestinationMode.homeRoot,
        ImportDestinationMode.separateFolder,
      ]) {
        final preview = await CardPackageService.stageAndInspectPackage(
          sourceFile: exported.packageFile,
          currentCards: board,
        );
        await CardPackageService.commitStagedImport(
          preview: preview,
          activeCards: board,
          visibleCardIdsByParent: visible,
          destinationMode: mode,
          duplicatePolicy: DuplicatePolicy.importAsCopy,
        );
      }

      final finalIds = collectAllIds(board);
      expect(finalIds.toSet().length, finalIds.length);
      expect(
        finalIds.where((id) => id == 'simpleaac.starter.v2.feelings.sad').length,
        1,
      );
      expect(CardStorageService.hasDuplicateOrEmptyIds(board), isFalse);
    });

    test('importing batch with duplicate IDs assigns distinct IDs to every card',
        () async {
      final board = [starterSadCard()];
      final batchPkg = await CardPackageService.exportCardsToFile(
        itemsToExport: [
          starterSadCard(),
          AACCard(
            id: 'simpleaac.starter.v2.feelings.sad',
            label: 'Sad Copy',
            category: 'Feelings',
            colorValue: Colors.blue.value,
          ),
        ],
        outputDir: tempDir,
        packageName: 'Batch',
      );
      final preview = await CardPackageService.stageAndInspectPackage(
        sourceFile: batchPkg.packageFile,
        currentCards: board,
      );
      await CardPackageService.commitStagedImport(
        preview: preview,
        activeCards: board,
        visibleCardIdsByParent: {},
        destinationMode: ImportDestinationMode.homeRoot,
        duplicatePolicy: DuplicatePolicy.importAsCopy,
      );

      final allIds = collectAllIds(board);
      expect(allIds.length, 3);
      expect(allIds.toSet().length, 3);
    });
  });

  group('StarterPackService — tree-wide ID collision protection', () {
    test('does not re-insert Sad when already moved to Default or root', () {
      final root = StarterPackService.getStarterPackRootClone();
      final feelings =
          root.subCards.firstWhere((c) => c.id == 'simpleaac.starter.v2.feelings');
      final movedSad = feelings.subCards
          .firstWhere((c) => c.id == 'simpleaac.starter.v2.feelings.sad');
      feelings.subCards.remove(movedSad);
      final board = <AACCard>[root, movedSad];

      final res = StarterPackService.importStarterPack(board);
      expect(res.cardsAdded, 0);
      expect(CardStorageService.hasDuplicateOrEmptyIds(board), isFalse);
    });
  });

  group('CardStorageService — idempotent duplicate ID repair', () {
    test('repairs Galaxy-A34-style duplicate IDs without deleting cards or media',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final cardsFile = File('${tempDir.path}/aac_cards_v1.json');
      final backupFile = File('${tempDir.path}/aac_cards_v1.json.bak');

      final root = StarterPackService.getStarterPackRootClone();
      final dupSad = AACCard(
        id: 'simpleaac.starter.v2.feelings.sad',
        label: 'Sad',
        voicePath: '/tmp/custom_sad.m4a',
        category: 'Feelings',
        colorValue: Colors.blue.value,
      );
      final dupHappy = AACCard(
        id: 'simpleaac.starter.v2.feelings.happy',
        label: 'Happy',
        category: 'Feelings',
        colorValue: Colors.yellow.value,
      );
      root.subCards.add(dupSad);
      final corruptedBoard = <AACCard>[root, dupHappy];
      await cardsFile.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'cards': corruptedBoard.map((c) => c.toJson()).toList(),
        }),
        flush: true,
      );

      expect(CardStorageService.hasDuplicateOrEmptyIds(corruptedBoard), isTrue);
      final repaired = await CardStorageService.repairDuplicateCardIdsOnDisk(
        corruptedBoard,
        prefs: prefs,
        cardsFile: cardsFile,
        backupFile: backupFile,
      );

      expect(repaired, 2);
      expect(CardStorageService.hasDuplicateOrEmptyIds(corruptedBoard), isFalse);
      expect(File('${cardsFile.path}.pre_repair.bak').existsSync(), isTrue);
      final repairedRoot = corruptedBoard.first;
      final repairedDupSad = repairedRoot.subCards.last;
      final repairedDupHappy = corruptedBoard.last;
      expect(repairedDupSad.voicePath, '/tmp/custom_sad.m4a');
      expect(repairedDupSad.id, isNot('simpleaac.starter.v2.feelings.sad'));
      expect(repairedDupHappy.id, isNot('simpleaac.starter.v2.feelings.happy'));

      // Canonical starter card kept its original ID inside Feelings
      final feelings = repairedRoot.subCards
          .firstWhere((c) => c.id == 'simpleaac.starter.v2.feelings');
      expect(
        feelings.subCards
            .any((c) => c.id == 'simpleaac.starter.v2.feelings.sad'),
        isTrue,
      );

      // Idempotent on subsequent launch
      final secondRun = await CardStorageService.repairDuplicateCardIdsOnDisk(
        corruptedBoard,
        prefs: prefs,
        cardsFile: cardsFile,
        backupFile: backupFile,
      );
      expect(secondRun, 0);
    });
  });

  group('BackupService — restore ID preservation and malformed rejection', () {
    test('preserves valid IDs on normal full backup restore', () async {
      final original = [StarterPackService.getStarterPackRootClone()];
      final zipBytes = (await BackupService.buildBackupZip(original))!;
      final payload = await BackupService.restoreFromZipBytes(zipBytes);
      expect(payload.errorMessage, isNull);
      expect(
        collectAllIds(payload.cards),
        equals(collectAllIds(original)),
      );
    });

    test('rejects circular malformed backup safely', () async {
      final circularCards = [
        {
          'id': 'folder_1',
          'label': 'Loop',
          'type': 'folder',
          'category': 'General',
          'colorValue': Colors.blue.value,
          'subCards': [
            {
              'id': 'folder_1',
              'label': 'Loop Child',
              'type': 'word',
              'category': 'General',
              'colorValue': Colors.blue.value,
              'subCards': [],
            }
          ],
        }
      ];
      final archive = Archive()
        ..addFile(
          ArchiveFile(
            'cards.json',
            utf8.encode(jsonEncode(circularCards)).length,
            utf8.encode(jsonEncode(circularCards)),
          ),
        );
      final bytes = ZipEncoder().encode(archive)!;

      final info = await BackupService.inspectBackupZipBytes(bytes);
      expect(info.isValid, isFalse);

      final payload = await BackupService.restoreFromZipBytes(bytes);
      expect(payload.cards, isEmpty);
      expect(payload.errorMessage, isNotNull);
    });
  });
}
