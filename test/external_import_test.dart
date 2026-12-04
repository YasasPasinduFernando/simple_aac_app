import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/external_import_page.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/caregiver_lock_service.dart';
import 'package:simple_aac_app/services/external_import_service.dart';
import 'package:simple_aac_app/utils/external_import_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('aac_external_import'),
      (call) async => true,
    );
    CaregiverLockService.resetForTesting();
    await CaregiverLockService.instance.init();
    ExternalImportService.resetStateForTesting();
    tempDir = await Directory.systemTemp.createTemp('ext_import_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  List<AACCard> sampleCards() => [
        AACCard(
          id: 'c1',
          label: 'Hello',
          labelSinhala: 'හෙලෝ',
          labelTamil: 'வணக்கம்',
          category: 'Social',
          colorValue: Colors.blue.value,
        ),
      ];

  Future<File> writeZip(String name, Map<String, List<int>> entries) async {
    final archive = Archive();
    for (final e in entries.entries) {
      archive.addFile(ArchiveFile(e.key, e.value.length, e.value));
    }
    final bytes = ZipEncoder().encode(archive)!;
    final file = File('${tempDir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  group('ExternalImportService — Lifecycle, Deduplication & Classification', () {
    test('rejects duplicate operationId and concurrent active operations', () {
      expect(ExternalImportService.tryBeginOperation('op-1'), isTrue);
      expect(ExternalImportService.tryBeginOperation('op-2'), isFalse);
      ExternalImportService.endOperation();
      expect(ExternalImportService.tryBeginOperation('op-1'), isFalse);
      expect(ExternalImportService.tryBeginOperation('op-2'), isTrue);
      ExternalImportService.endOperation();
    });

    test('parses ExternalImportRequest from native map', () {
      final req = ExternalImportRequest.fromMap({
        'operationId': 'op-abc',
        'stagedPath': '/data/cache/import_1.zip',
        'displayName': 'Hello.simpleaac.zip',
        'mimeType': 'application/zip',
        'sizeBytes': 162000,
        'action': 'android.intent.action.VIEW',
        'errorCode': null,
      });
      expect(req.operationId, 'op-abc');
      expect(req.displayName, 'Hello.simpleaac.zip');
      expect(req.sizeBytes, 162000);
      expect(req.errorCode, isNull);
    });

    test('recognizes valid shared card package without relying on filename', () async {
      final cards = sampleCards();
      final exported = await CardPackageService.exportCardsToFile(
        itemsToExport: cards,
        outputDir: tempDir,
        packageName: 'Hello',
      );
      final stagedCopy = File('${tempDir.path}/content_uri_no_ext');
      await exported.packageFile.copy(stagedCopy.path);

      final inspection = await ExternalImportService.inspectStagedFile(
        stagedFile: stagedCopy,
        displayName: 'received_file',
        currentCards: const [],
      );

      expect(inspection.kind, ExternalArchiveKind.cardPackage);
      expect(inspection.cardPreview, isNotNull);
      expect(inspection.cardPreview!.totalCardCount, 1);
      await inspection.cardPreview!.disposeStaging();
    });

    test('recognizes valid full backup and extracts timestamp', () async {
      final zipBytes = (await BackupService.buildBackupZip(sampleCards()))!;
      final staged = File('${tempDir.path}/backup.zip');
      await staged.writeAsBytes(zipBytes, flush: true);

      final inspection = await ExternalImportService.inspectStagedFile(
        stagedFile: staged,
        displayName: 'SimpleAAC_Backup_2026-12-05_094100.zip',
        currentCards: const [],
      );

      expect(inspection.kind, ExternalArchiveKind.fullBackup);
      expect(inspection.backupPreview, isNotNull);
      expect(inspection.backupPreview!.totalCardCount, 1);
      expect(inspection.backupCreatedAt, DateTime(2026, 12, 5, 9, 41, 0));
    });

    test('rejects unrelated ZIP archive without mutating data', () async {
      final unrelated = await writeZip('other.zip', {
        'readme.txt': utf8.encode('not a simple aac file'),
      });
      final inspection = await ExternalImportService.inspectStagedFile(
        stagedFile: unrelated,
        displayName: 'OtherFile.zip',
        currentCards: const [],
      );
      expect(inspection.kind, ExternalArchiveKind.invalid);
      expect(inspection.errorCode, 'NOT_SIMPLE_AAC_FILE');
    });

    test('rejects corrupted, empty, and missing files', () async {
      final corrupt = File('${tempDir.path}/corrupt.zip');
      await corrupt.writeAsBytes([1, 2, 3, 4, 5, 6, 7], flush: true);
      final r1 = await ExternalImportService.inspectStagedFile(
        stagedFile: corrupt,
        displayName: 'corrupt.zip',
        currentCards: const [],
      );
      expect(r1.kind, ExternalArchiveKind.invalid);
      expect(r1.errorCode, 'CORRUPTED_ARCHIVE');

      final empty = File('${tempDir.path}/empty.zip');
      await empty.writeAsBytes(const [], flush: true);
      final r2 = await ExternalImportService.inspectStagedFile(
        stagedFile: empty,
        displayName: 'empty.zip',
        currentCards: const [],
      );
      expect(r2.errorCode, 'INCOMPLETE_OR_READ_FAILED');

      final r3 = await ExternalImportService.inspectStagedFile(
        stagedFile: File('${tempDir.path}/missing.zip'),
        displayName: 'missing.zip',
        currentCards: const [],
      );
      expect(r3.errorCode, 'FILE_UNAVAILABLE');
    });

    test('rejects path traversal and duplicate ZIP entries', () async {
      final traversal = await writeZip('evil.zip', {
        '../../etc/passwd': utf8.encode('root:x:0:0'),
        'cards.json': utf8.encode('[]'),
      });
      final r1 = await ExternalImportService.inspectStagedFile(
        stagedFile: traversal,
        displayName: 'evil.zip',
        currentCards: const [],
      );
      expect(r1.kind, ExternalArchiveKind.invalid);
      expect(r1.errorCode, 'UNSAFE_ARCHIVE');

      final absFile = await writeZip('abs.zip', {
        '/etc/passwd': utf8.encode('root:x:0:0'),
        'cards.json': utf8.encode('[]'),
      });
      final r2 = await ExternalImportService.inspectStagedFile(
        stagedFile: absFile,
        displayName: 'abs.zip',
        currentCards: const [],
      );
      expect(r2.errorCode, 'UNSAFE_ARCHIVE');
    });

    test('rejects ZIP bomb / excessive compression ratio', () async {
      final bigZeros = List<int>.filled(1024 * 1024, 65);
      final bomb = await writeZip('bomb.zip', {
        'cards.json': bigZeros,
      });
      final res = await ExternalImportService.inspectStagedFile(
        stagedFile: bomb,
        displayName: 'bomb.zip',
        currentCards: const [],
      );
      expect(res.kind, ExternalArchiveKind.invalid);
      expect(res.errorCode, 'UNSAFE_EXPANSION');
    });
  });

  group('ExternalImportStrings — EN/SI/TA Localization', () {
    test('provides non-empty translations for all error codes', () {
      const codes = [
        'NOT_SIMPLE_AAC_FILE',
        'CORRUPTED_ARCHIVE',
        'INCOMPLETE_OR_READ_FAILED',
        'OFFLINE_REMOTE_FILE',
        'PERMISSION_DENIED',
        'FILE_TOO_LARGE',
        'INSUFFICIENT_STORAGE',
        'UNSUPPORTED_VERSION',
        'UNSAFE_ARCHIVE',
        'CAREGIVER_CANCELLED',
        'CONCURRENT_OPERATION',
        'MULTIPLE_FILES_NOT_SUPPORTED',
        'SAFETY_SNAPSHOT_FAILED',
        'RESTORE_FAILED_PRESERVED',
      ];
      for (final lang in ['en', 'si', 'ta']) {
        final s = ExternalImportStrings(lang);
        for (final c in codes) {
          final copy = s.errorCopy(c);
          expect(copy.heading.trim(), isNotEmpty);
          expect(copy.body.trim(), isNotEmpty);
        }
      }
    });
  });

  group('ExternalImportPage — Caregiver Lock & Preview UI', () {
    testWidgets('enforces Caregiver Lock before revealing package preview',
        (tester) async {
      await CaregiverLockService.instance.setEnabled(true);
      final staged = await tester.runAsync(() async {
        final exported = await CardPackageService.exportCardsToFile(
          itemsToExport: sampleCards(),
          outputDir: tempDir,
          packageName: 'Hello',
        );
        final f = File('${tempDir.path}/locked.simpleaac.zip');
        await exported.packageFile.copy(f.path);
        return f;
      });
      final stagedLen = await tester.runAsync(() => staged!.length()) ?? 0;

      await tester.pumpWidget(
        MaterialApp(
          home: ExternalImportPage(
            request: ExternalImportRequest(
              operationId: 'op-lock',
              stagedPath: staged!.path,
              displayName: 'Hello.simpleaac.zip',
              sizeBytes: stagedLen,
            ),
            language: 'en',
            currentCards: const [],
            visibleCardIdsByParent: const {},
            buildBackupSettings: () => {},
            onCardsChanged: () {},
            onApplyFullRestore: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Caregiver approval needed'), findsOneWidget);
      expect(find.text('Unlock preview'), findsOneWidget);
      expect(find.text('Valid card package'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('renders card package preview and full backup confirmation gate',
        (tester) async {
      final staged = await tester.runAsync(() async {
        final f = await writeZip('SimpleAAC_Backup_2026-12-05_094100.zip', {
          'cards.json': utf8.encode(
            jsonEncode(sampleCards().map((c) => c.toJson()).toList()),
          ),
        });
        return f;
      });
      final zipBytesLen = await tester.runAsync(() => staged!.length()) ?? 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: ExternalImportPage(
            request: ExternalImportRequest(
              operationId: 'op-backup',
              stagedPath: staged!.path,
              displayName: 'SimpleAAC_Backup_2026-12-05_094100.zip',
              sizeBytes: zipBytesLen,
            ),
            language: 'en',
            currentCards: const [],
            visibleCardIdsByParent: const {},
            buildBackupSettings: () => {},
            onCardsChanged: () {},
            onApplyFullRestore: (_) async {},
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump();
        if (find.text('Backup ready to restore').evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }

      expect(find.text('Backup ready to restore'), findsOneWidget);
      expect(find.text('Valid full backup'), findsOneWidget);

      final restoreBtnFinder = find.widgetWithText(FilledButton, 'Restore backup');
      expect(restoreBtnFinder, findsOneWidget);
      expect(tester.widget<FilledButton>(restoreBtnFinder).onPressed, isNull);

      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(tester.widget<FilledButton>(restoreBtnFinder).onPressed, isNotNull);
    });
  });
}
