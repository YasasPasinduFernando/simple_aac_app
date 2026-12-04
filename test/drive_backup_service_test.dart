import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/drive_backup_service.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('aac_backup');
  MethodCall? lastCall;
  Object? mockResponse;

  setUp(() {
    lastCall = null;
    mockResponse = null;
    SharedPreferences.setMockInitialValues({});
    DriveBackupService.isSupportedPlatformOverride = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      lastCall = call;
      if (mockResponse is PlatformException) {
        throw mockResponse as PlatformException;
      }
      return mockResponse;
    });
  });

  tearDown(() {
    DriveBackupService.isSupportedPlatformOverride = null;
    DriveBackupService.createDocumentOverride = null;
    DriveBackupService.openDocumentOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('formatBackupFilename produces timestamped zip filename', () {
    final name = DriveBackupService.formatBackupFilename(
      DateTime(2026, 12, 4, 20, 45, 0),
    );
    expect(name, 'SimpleAAC_Backup_2026-12-04_204500.zip');
  });

  test('createDocumentFromFile handles exported, cancelled, no_provider, and errors', () async {
    mockResponse = {
      'status': 'exported',
      'bytesWritten': 4096,
      'displayName': 'SimpleAAC_Backup_2026-12-04_204500.zip',
      'providerAuthority': 'com.google.android.apps.docs.storage',
    };
    final ok = await DriveBackupService.createDocumentFromFile(
      filePath: '/tmp/test.zip',
      suggestedName: 'SimpleAAC_Backup_2026-12-04_204500.zip',
    );
    expect(lastCall?.method, 'createDocumentFromFile');
    expect(ok.status, DriveSafCreateStatus.exported);
    expect(ok.bytesWritten, 4096);
    expect(ok.isDriveProvider, isTrue);

    mockResponse = {'status': 'cancelled'};
    final cancelled = await DriveBackupService.createDocumentFromFile(
      filePath: '/tmp/test.zip',
      suggestedName: 'SimpleAAC_Backup.zip',
    );
    expect(cancelled.status, DriveSafCreateStatus.cancelled);

    mockResponse = {'status': 'no_provider'};
    final noProv = await DriveBackupService.createDocumentFromFile(
      filePath: '/tmp/test.zip',
      suggestedName: 'SimpleAAC_Backup.zip',
    );
    expect(noProv.status, DriveSafCreateStatus.noProvider);

    mockResponse = {'status': 'error', 'code': 'INCOMPLETE_WRITE'};
    final err = await DriveBackupService.createDocumentFromFile(
      filePath: '/tmp/test.zip',
      suggestedName: 'SimpleAAC_Backup.zip',
    );
    expect(err.status, DriveSafCreateStatus.error);
    expect(err.errorCode, 'INCOMPLETE_WRITE');
  });

  test('openDocumentToTempFile handles unknown size, partial download, and insufficient storage', () async {
    mockResponse = {
      'status': 'staged',
      'filePath': '/tmp/drive_backup_1.zip',
      'displayName': 'backup.zip',
      'sizeBytes': 12345,
      'expectedSizeBytes': -1,
      'providerAuthority': 'com.google.android.apps.docs.storage',
    };
    final staged = await DriveBackupService.openDocumentToTempFile();
    expect(lastCall?.method, 'openDocumentToTempFile');
    expect(staged.status, DriveSafOpenStatus.staged);
    expect(staged.expectedSizeBytes, -1);
    expect(staged.sizeBytes, 12345);

    mockResponse = {'status': 'error', 'code': 'PARTIAL_DOWNLOAD'};
    final partial = await DriveBackupService.openDocumentToTempFile();
    expect(partial.status, DriveSafOpenStatus.error);
    expect(partial.errorCode, 'PARTIAL_DOWNLOAD');

    mockResponse = {'status': 'error', 'code': 'INSUFFICIENT_STORAGE'};
    final lowSpace = await DriveBackupService.openDocumentToTempFile();
    expect(lowSpace.status, DriveSafOpenStatus.error);
    expect(lowSpace.errorCode, 'INSUFFICIENT_STORAGE');
  });

  test('DriveBackupErrorMapper maps every failure condition cleanly', () {
    expect(
      DriveBackupErrorMapper.fromCode('NO_PROVIDER', isExport: true).primaryAction,
      DriveRecoveryAction.shareBackup,
    );
    expect(
      DriveBackupErrorMapper.fromCode('WRONG_PACKAGE_TYPE', isExport: false).primaryAction,
      DriveRecoveryAction.importSharedCards,
    );
    expect(
      DriveBackupErrorMapper.fromCode('QUOTA_EXCEEDED', isExport: true).title,
      'Cloud storage is full',
    );
    expect(
      DriveBackupErrorMapper.fromCode('SNAPSHOT_FAILED', isExport: false).title,
      'Safety backup could not be created',
    );
    expect(
      DriveBackupErrorMapper.fromCode('CORRUPTED_BACKUP', isExport: false).title,
      'Backup file could not be read',
    );
  });

  test('Last export timestamp persists locally and is distinct from sync', () async {
    expect(await DriveBackupService.getLastExportTimestamp(), isNull);
    final now = DateTime(2026, 12, 4, 21, 30, 0);
    await DriveBackupService.recordLastExportTimestamp(now);
    final loaded = await DriveBackupService.getLastExportTimestamp();
    expect(loaded, now);
  });

  test('BackupService rejects .simpleaac.zip card packages during Drive restore inspection', () async {
    final tempDir = Directory.systemTemp.createTempSync('drive_pkg_reject_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final card = AACCard(id: 'c1', label: 'Water', colorValue: 0xFF0277BD);
    final exported = await CardPackageService.exportCardsToFile(
      itemsToExport: [card],
      outputDir: tempDir,
      packageName: 'Water',
    );
    final bytes = await exported.packageFile.readAsBytes();
    final info = await BackupService.inspectBackupZipBytes(bytes);
    expect(info.isCardPackage, isTrue);
    expect(info.isValid, isFalse);
  });

  testWidgets('HomeDrawer displays Back Up to Drive and Restore from Drive in Light and Dark modes', (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: HomeDrawer(
              selectedCategory: 'All',
              currentLanguageLabel: 'English',
              gridColumns: 2,
              visibleCardsLabel: 'All',
              isEditMode: false,
              showTtsInput: true,
              orientationLabel: 'Portrait',
              fullScreen: false,
              headerColor: Colors.blue,
              headerTextColor: Colors.white,
              hideTtsText: false,
              useImageOverlayLabel: false,
              applyTextColorToCards: false,
              isDarkMode: brightness == Brightness.dark,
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
              onShowGrid: () {},
              onShowVisibleCount: () {},
              onBackup: () {},
              onRestore: () {},
              onBackupToDrive: () {},
              onRestoreFromDrive: () {},
              onResetSettings: () {},
              speechStatusLabel: 'Ready',
              onShowAbout: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Back Up to Drive'),
        150,
        scrollable: scrollable,
      );
      expect(find.text('Back Up to Drive'), findsOneWidget);
      await tester.pumpAndSettle();
      if (find.text('Restore from Drive').evaluate().isEmpty) {
        await tester.drag(scrollable, const Offset(0, -150));
        await tester.pumpAndSettle();
      }
      expect(find.text('Restore from Drive'), findsOneWidget);
    }
  });
}
