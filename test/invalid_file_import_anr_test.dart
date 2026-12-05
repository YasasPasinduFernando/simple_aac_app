import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/external_import_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('invalid_import_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  File writeMp4File(String name, {int sizeBytes = 64}) {
    final f = File('${tempDir.path}/$name');
    final raf = f.openSync(mode: FileMode.write);
    try {
      // ISO Base Media File Format header: size + "ftypmp42"
      raf.writeFromSync([
        0x00,
        0x00,
        0x00,
        0x18,
        0x66,
        0x74,
        0x79,
        0x70,
        0x6D,
        0x70,
        0x34,
        0x32,
      ]);
      if (sizeBytes > 12) {
        raf.setPositionSync(sizeBytes - 1);
        raf.writeByteSync(0x00);
      }
    } finally {
      raf.closeSync();
    }
    return f;
  }

  File writeValidCardPackage(String name) {
    final f = File('${tempDir.path}/$name');
    final encoder = ZipFileEncoder();
    encoder.create(f.path);
    final manifest = jsonEncode({
      'packageType': CardPackageService.packageType,
      'formatVersion': 1,
      'packageId': 'pkg_test_1',
      'packageName': 'Hello',
      'exportedAt': '2026-12-05T10:00:00Z',
      'rootItemCount': 1,
      'totalCardCount': 1,
      'totalFolderCount': 0,
    });
    final cards = jsonEncode([
      AACCard(
        id: 'hello_card_1',
        label: 'Hello',
        category: 'Social',
        colorValue: Colors.amber.value,
      ).toJson(),
    ]);
    encoder.addArchiveFile(
      ArchiveFile('manifest.json', utf8.encode(manifest).length, utf8.encode(manifest)),
    );
    encoder.addArchiveFile(
      ArchiveFile('package/cards.json', utf8.encode(cards).length, utf8.encode(cards)),
    );
    encoder.close();
    return f;
  }

  File writeUnrelatedZip(String name) {
    final f = File('${tempDir.path}/$name');
    final encoder = ZipFileEncoder();
    encoder.create(f.path);
    final bytes = utf8.encode('hello world');
    encoder.addArchiveFile(ArchiveFile('readme.txt', bytes.length, bytes));
    encoder.close();
    return f;
  }

  File writeFullBackupZip(String name) {
    final f = File('${tempDir.path}/$name');
    final encoder = ZipFileEncoder();
    encoder.create(f.path);
    final cards = jsonEncode([
      AACCard(
        id: 'backup_card_1',
        label: 'Backup Word',
        category: 'General',
        colorValue: Colors.blue.value,
      ).toJson(),
    ]);
    encoder.addArchiveFile(
      ArchiveFile('cards.json', utf8.encode(cards).length, utf8.encode(cards)),
    );
    encoder.close();
    return f;
  }

  group('Early Rejection of Unsupported Files (ANR Prevention)', () {
    test('rejects small and large MP4 files immediately via 4-byte header', () async {
      final smallMp4 = writeMp4File('clip.mp4', sizeBytes: 1024);
      final largeMp4 = writeMp4File('movie.mp4', sizeBytes: 40 * 1024 * 1024);

      expect(await CardPackageService.hasValidZipHeader(smallMp4), isFalse);
      expect(await CardPackageService.hasValidZipHeader(largeMp4), isFalse);

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: largeMp4,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.unsupportedFormat,
          ),
        ),
      );

      final backupResult = await BackupService.inspectBackupZipFile(largeMp4);
      expect(backupResult.isValid, isFalse);

      final extResult = await ExternalImportService.inspectStagedFile(
        stagedFile: largeMp4,
        displayName: 'movie.mp4',
        currentCards: const [],
      );
      expect(extResult.kind, ExternalArchiveKind.invalid);
      expect(extResult.errorCode, 'CORRUPTED_ARCHIVE');
    });

    test('rejects MP4 renamed to .zip and binary renamed to .sacc', () async {
      final fakeZip = writeMp4File('renamed.zip', sizeBytes: 2048);
      final fakeSacc = File('${tempDir.path}/corrupt.sacc')
        ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: fakeZip,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.unsupportedFormat,
          ),
        ),
      );

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: fakeSacc,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.unsupportedFormat,
          ),
        ),
      );
    });

    test('rejects empty, truncated ZIP, unrelated ZIP, oversized, and full backup in card route',
        () async {
      final emptyFile = File('${tempDir.path}/empty.sacc')..writeAsBytesSync([]);
      final truncatedZip = File('${tempDir.path}/truncated.zip')
        ..writeAsBytesSync([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0xFF, 0xFF]);
      final unrelatedZip = writeUnrelatedZip('other.zip');
      final backupZip = writeFullBackupZip('backup.sacc');
      final oversizedFile = writeMp4File('huge.sacc', sizeBytes: 105 * 1024 * 1024);

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: emptyFile,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.emptyFile,
          ),
        ),
      );

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: truncatedZip,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.corruptedArchive,
          ),
        ),
      );

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: unrelatedZip,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.unsupportedFormat,
          ),
        ),
      );

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: backupZip,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.fullBackupWrongRoute,
          ),
        ),
      );

      await expectLater(
        () => CardPackageService.stageAndInspectPackage(
          sourceFile: oversizedFile,
          currentCards: const [],
        ),
        throwsA(
          isA<CardPackageException>().having(
            (e) => e.code,
            'code',
            CardPackageErrorCode.fileTooLarge,
          ),
        ),
      );
    });

    test('still accepts valid .simpleaac.zip, .sacc, and WhatsApp-renamed packages after invalid attempts',
        () async {
      final validSacc = writeValidCardPackage('Hello.sacc');
      final whatsappRenamed = writeValidCardPackage('DOC-20261205-WA0001.zip');

      final preview1 = await CardPackageService.stageAndInspectPackage(
        sourceFile: validSacc,
        currentCards: const [],
      );
      expect(preview1.totalCardCount, 1);
      await preview1.disposeStaging();

      final preview2 = await CardPackageService.stageAndInspectPackage(
        sourceFile: whatsappRenamed,
        currentCards: const [],
      );
      expect(preview2.totalCardCount, 1);
      await preview2.disposeStaging();
    });

    test(
        'pickAndStageArchiveFile supports sequential unsupported, cancelled, and valid retries',
        () async {
      const channel = MethodChannel('aac_external_import');
      final validZip = writeValidCardPackage('Angry.simpleaac.zip');
      var callCount = 0;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pickAndStageArchiveFile') {
          callCount += 1;
          if (callCount == 1) {
            return <String, dynamic>{
              'operationId': 'op-1',
              'errorCode': 'UNSUPPORTED_FORMAT',
              'displayName': 'sample.mp3',
            };
          }
          if (callCount == 2) {
            return <String, dynamic>{'cancelled': true};
          }
          return <String, dynamic>{
            'operationId': 'op-3',
            'stagedPath': validZip.path,
            'displayName': 'Angry.simpleaac.zip',
            'errorCode': null,
          };
        }
        if (call.method == 'cleanupStagedFile') {
          return true;
        }
        return null;
      });

      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final first = await ExternalImportService.pickAndStageArchiveFile(
        maxBytes: CardPackageService.maxCompressedBytes,
      );
      expect(first.cancelled, isFalse);
      expect(first.errorCode, 'UNSUPPORTED_FORMAT');
      expect(first.stagedPath, isNull);

      final second = await ExternalImportService.pickAndStageArchiveFile(
        maxBytes: CardPackageService.maxCompressedBytes,
      );
      expect(second.cancelled, isTrue);
      expect(second.errorCode, isNull);

      final third = await ExternalImportService.pickAndStageArchiveFile(
        maxBytes: CardPackageService.maxCompressedBytes,
      );
      expect(third.cancelled, isFalse);
      expect(third.errorCode, isNull);
      expect(third.stagedPath, validZip.path);

      final preview = await CardPackageService.stageAndInspectPackage(
        sourceFile: File(third.stagedPath!),
        currentCards: const [],
      );
      expect(preview.totalCardCount, 1);
      await preview.disposeStaging();
    });
  });
}
