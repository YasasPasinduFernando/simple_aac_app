import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_storage_service.dart';
import 'package:simple_aac_app/services/external_import_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const backupChannel = MethodChannel('aac_backup');
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('aac_mem_safe_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory' ||
          call.method == 'getTemporaryDirectory') {
        return tempRoot.path;
      }
      return tempRoot.path;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(backupChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('File-based buildBackupZipFile, inspectBackupZipFile, and restoreFromZipFile round-trip', () async {
    final mediaFile = File('${tempRoot.path}/hello.png');
    // Minimal 1x1 PNG header bytes
    await mediaFile.writeAsBytes(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);

    final card = AACCard(
      id: 'card_1',
      label: 'Hello',
      imagePath: mediaFile.path,
      category: 'Social',
      colorValue: 0xFF4CAF50,
    );

    final outZip = File('${tempRoot.path}/streamed_backup.zip');
    final built = await BackupService.buildBackupZipFile(
      [card],
      outputFile: outZip,
      settings: {'language': 'English', 'gridColumns': 3},
    );
    expect(built, isNotNull);
    expect(await outZip.exists(), isTrue);

    final info = await BackupService.inspectBackupZipFile(outZip);
    expect(info.isValid, isTrue);
    expect(info.totalCardCount, 1);
    expect(info.mediaFileCount, 1);
    expect(info.hasSettings, isTrue);

    final payload = await BackupService.restoreFromZipFile(outZip);
    expect(payload.errorMessage, isNull);
    expect(payload.cards.length, 1);
    expect(payload.cards.first.id, 'card_1');
    expect(payload.settings['language'], 'English');
  });

  test('saveFileToDownloads sends filePath and fileName without byte payload', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(backupChannel, (call) async {
      captured = call;
      return 'content://downloads/public_downloads/1';
    });

    final dummy = File('${tempRoot.path}/export.zip');
    await dummy.writeAsBytes([1, 2, 3, 4]);

    final uri = await BackupService.saveFileToDownloads(dummy.path, 'aac_backup.zip');
    expect(uri, 'content://downloads/public_downloads/1');
    expect(captured?.method, 'saveFileToDownloads');
    final args = captured?.arguments as Map<dynamic, dynamic>;
    expect(args['filePath'], dummy.path);
    expect(args['fileName'], 'aac_backup.zip');
    expect(args.containsKey('bytes'), isFalse);
  });

  test('BackupService rejects ZIP bomb ratio and path traversal in file-based APIs', () async {
    // 1) Excessive compression ratio (> 100x)
    final bombZip = File('${tempRoot.path}/bomb.zip');
    final bombArchive = Archive();
    final zeroPayload = List<int>.filled(2 * 1024 * 1024, 0);
    bombArchive.addFile(ArchiveFile('cards.json', zeroPayload.length, zeroPayload));
    await bombZip.writeAsBytes(ZipEncoder().encode(bombArchive)!);

    final bombInfo = await BackupService.inspectBackupZipFile(bombZip);
    expect(bombInfo.isValid, isFalse);

    final bombRestore = await BackupService.restoreFromZipFile(bombZip);
    expect(bombRestore.cards, isEmpty);
    expect(bombRestore.errorMessage, isNotNull);

    // 2) Path traversal entry
    final slipZip = File('${tempRoot.path}/slip.zip');
    final slipArchive = Archive();
    final evilBytes = utf8.encode('evil');
    slipArchive.addFile(ArchiveFile('../escape.txt', evilBytes.length, evilBytes));
    await slipZip.writeAsBytes(ZipEncoder().encode(slipArchive)!);

    final slipInfo = await BackupService.inspectBackupZipFile(slipZip);
    expect(slipInfo.isValid, isFalse);
  });

  test('createPreRestoreSafetySnapshot creates verified archive file', () async {
    final card = AACCard(
      id: 'snap_1',
      label: 'Snap',
      category: 'General',
      colorValue: 0xFF2196F3,
    );
    final snapPath = await BackupService.createPreRestoreSafetySnapshot(
      [card],
      settings: {'language': 'English'},
      overrideDir: tempRoot,
    );
    expect(snapPath, isNotNull);
    final snapFile = File(snapPath!);
    expect(await snapFile.exists(), isTrue);
    final info = await BackupService.inspectBackupZipFile(snapFile);
    expect(info.isValid, isTrue);
    expect(info.totalCardCount, 1);
  });

  test('ExternalImportService recognizes WhatsApp-renamed full backup ZIP from disk', () async {
    final waZip = File('${tempRoot.path}/DOC-20261204-WA0111.zip');
    final card = AACCard(
      id: 'wa_card_1',
      label: 'Water',
      category: 'Needs',
      colorValue: 0xFF03A9F4,
    );
    await BackupService.buildBackupZipFile([card], outputFile: waZip);

    final inspection = await ExternalImportService.inspectStagedFile(
      stagedFile: waZip,
      displayName: 'DOC-20261204-WA0111.zip',
      currentCards: const [],
    );
    expect(inspection.kind, ExternalArchiveKind.fullBackup);
    expect(inspection.backupPreview?.isValid, isTrue);
    expect(CardStorageService.countCards([card]), 1);
  });

  test('.sacc and .zip exports produce identical archive bytes/size and validate via internal schema', () async {
    final card = AACCard(
      id: 'sacc_1',
      label: 'Hello',
      category: 'Social',
      colorValue: 0xFF4CAF50,
    );
    final defaultZipFile = File('${tempRoot.path}/${BackupService.formatManualBackupFilename()}');
    final saccFile = File('${tempRoot.path}/legacy_export.sacc');
    expect(defaultZipFile.path.endsWith('.zip'), isTrue);

    await BackupService.buildBackupZipFile([card], outputFile: defaultZipFile);
    await BackupService.buildBackupZipFile([card], outputFile: saccFile);
    expect(await saccFile.length(), await defaultZipFile.length());

    final inspection = await ExternalImportService.inspectStagedFile(
      stagedFile: saccFile,
      displayName: saccFile.path.split('/').last,
      currentCards: const [],
    );
    expect(inspection.kind, ExternalArchiveKind.fullBackup);
    expect(inspection.backupPreview?.isValid, isTrue);

    // Malicious non-ZIP renamed to .sacc is rejected
    final fakeSacc = File('${tempRoot.path}/malicious.sacc');
    await fakeSacc.writeAsString('not a zip archive');
    final fakeInspection = await ExternalImportService.inspectStagedFile(
      stagedFile: fakeSacc,
      displayName: 'malicious.sacc',
      currentCards: const [],
    );
    expect(fakeInspection.kind, ExternalArchiveKind.invalid);
  });
}
