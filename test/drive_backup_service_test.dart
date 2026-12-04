import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/pages/google_drive_backup_page.dart';
import 'package:simple_aac_app/services/backup_service.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/google_drive_backup_service.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('aac_drive');
  final List<MethodCall> methodCalls = [];
  dynamic Function(MethodCall call)? mockHandler;

  setUp(() {
    methodCalls.clear();
    mockHandler = null;
    SharedPreferences.setMockInitialValues({});
    GoogleDriveBackupService.isSupportedPlatformOverride = true;
    GoogleDriveBackupService.progressStreamOverride = const Stream.empty();
    GoogleDriveBackupService.checkEnvironmentOverride = () async =>
        const DriveEnvironmentInfo(hasGms: true, isOnline: true, sdkInt: 34);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      methodCalls.add(call);
      if (mockHandler != null) return mockHandler!(call);
      return {'status': 'ok'};
    });
  });

  tearDown(() {
    GoogleDriveBackupService.isSupportedPlatformOverride = null;
    GoogleDriveBackupService.checkEnvironmentOverride = null;
    GoogleDriveBackupService.progressStreamOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('formatBackupFilename produces timestamped zip filename', () {
    final name = GoogleDriveBackupService.formatBackupFilename(
      DateTime(2026, 12, 5, 1, 20, 30),
    );
    expect(name, 'SimpleAAC_Backup_2026-12-05_012030.zip');
  });

  test('chooseGoogleAccount and authorizeDriveAppData handle selection, cancel, and OAUTH_NOT_CONFIGURED', () async {
    mockHandler = (call) {
      if (call.method == 'chooseGoogleAccount') {
        return {'status': 'selected', 'email': 'caregiver@gmail.com'};
      }
      if (call.method == 'authorizeDriveAppData') {
        return {'status': 'error', 'code': 'OAUTH_NOT_CONFIGURED'};
      }
      return null;
    };

    final acct = await GoogleDriveBackupService.chooseGoogleAccount();
    expect(acct.email, 'caregiver@gmail.com');
    expect(acct.cancelled, isFalse);

    final auth = await GoogleDriveBackupService.authorizeDriveAppData(acct.email!);
    expect(auth.authorized, isFalse);
    expect(auth.errorCode, 'OAUTH_NOT_CONFIGURED');

    final errInfo = GoogleDriveErrorMapper.fromCode(auth.errorCode);
    expect(errInfo.kind, GoogleDriveErrorKind.oauthNotConfigured);
    expect(errInfo.canRetry, isFalse);
  });

  test('Account switching isolates per-account last backup timestamps', () async {
    await GoogleDriveBackupService.saveLastBackupInfo(
      'alice@gmail.com',
      CloudBackupMetadata(
        id: 'f1',
        name: 'SimpleAAC_Backup_1.zip',
        sizeBytes: 1024,
        md5Checksum: 'abc',
        modifiedTime: DateTime(2026, 12, 4, 10, 0),
      ),
    );
    await GoogleDriveBackupService.saveLastBackupInfo(
      'bob@gmail.com',
      CloudBackupMetadata(
        id: 'f2',
        name: 'SimpleAAC_Backup_2.zip',
        sizeBytes: 2048,
        md5Checksum: 'def',
        modifiedTime: DateTime(2026, 12, 5, 12, 0),
      ),
    );

    final alice = await GoogleDriveBackupService.getLastBackupInfo('alice@gmail.com');
    final bob = await GoogleDriveBackupService.getLastBackupInfo('bob@gmail.com');
    expect(alice.sizeBytes, 1024);
    expect(bob.sizeBytes, 2048);
    expect(alice.time, DateTime(2026, 12, 4, 10, 0));
    expect(bob.time, DateTime(2026, 12, 5, 12, 0));
  });

  test('GoogleDriveErrorMapper maps all required failure conditions cleanly', () {
    expect(
      GoogleDriveErrorMapper.fromCode('NETWORK_UNAVAILABLE').kind,
      GoogleDriveErrorKind.noInternet,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('GMS_UNAVAILABLE').kind,
      GoogleDriveErrorKind.gmsUnavailable,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('AUTH_EXPIRED').needsReauth,
      isTrue,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('INSUFFICIENT_CLOUD_STORAGE').kind,
      GoogleDriveErrorKind.insufficientCloudStorage,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('INSUFFICIENT_DEVICE_STORAGE').kind,
      GoogleDriveErrorKind.insufficientDeviceStorage,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('NO_BACKUP_FOUND').kind,
      GoogleDriveErrorKind.noBackupFound,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('DOWNLOAD_INTERRUPTED').kind,
      GoogleDriveErrorKind.downloadInterrupted,
    );
    expect(
      GoogleDriveErrorMapper.fromCode('CORRUPTED_BACKUP').kind,
      GoogleDriveErrorKind.invalidOrIncompatibleBackup,
    );
  });

  testWidgets('GoogleDriveBackupPage connects account, uploads verified backup, and disconnects', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('gdrive_up_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null));

    final card = AACCard(id: 'c1', label: 'Hello', colorValue: 0xFF0277BD);
    final validZip = await tester.runAsync(() => BackupService.buildBackupZip([card]));
    expect(validZip, isNotNull);

    final progressController = StreamController<DriveTransferProgressEvent>.broadcast();
    GoogleDriveBackupService.progressStreamOverride = progressController.stream;

    mockHandler = (call) {
      switch (call.method) {
        case 'chooseGoogleAccount':
          return {'status': 'selected', 'email': 'parent@gmail.com'};
        case 'authorizeDriveAppData':
          return {'status': 'authorized'};
        case 'listCloudBackups':
          return {'status': 'ok', 'files': []};
        case 'uploadBackup':
          return {
            'status': 'uploaded',
            'id': 'drive_file_1',
            'name': 'SimpleAAC_Backup_2026-12-05_012030.zip',
            'sizeBytes': validZip!.length,
            'md5Checksum': 'abc123',
            'modifiedTime': '2026-12-05T01:20:30Z',
          };
        case 'disconnectAccount':
          return true;
      }
      return null;
    };

    await tester.pumpWidget(
      MaterialApp(
        home: GoogleDriveBackupPage(
          language: 'en',
          cardCount: 1,
          folderCount: 0,
          onBuildBackupZip: () async => validZip,
          onApplyFullRestore: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not connected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gdrive_connect_btn')));
    await tester.pumpAndSettle();
    expect(find.text('parent@gmail.com'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('gdrive_backup_now_btn')));
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      if (find.textContaining('Backup uploaded & verified').evaluate().isNotEmpty &&
          find.byType(LinearProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    expect(methodCalls.any((c) => c.method == 'uploadBackup'), isTrue);
    expect(find.textContaining('Backup uploaded & verified'), findsOneWidget);

    final scaffoldCtx = tester.element(find.byType(GoogleDriveBackupPage));
    ScaffoldMessenger.of(scaffoldCtx).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Disconnect Account'));
    await tester.tap(find.text('Disconnect Account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(
      methodCalls.any((c) => c.method == 'disconnectAccount'),
      isTrue,
      reason: 'Calls: ${methodCalls.map((c) => c.method).toList()}',
    );
    expect(find.text('Not connected'), findsOneWidget);
    await progressController.close();
  });

  testWidgets('GoogleDriveBackupPage discovers backups, downloads, validates, and rejects card packages', (tester) async {
    final card = AACCard(id: 'c1', label: 'Water', colorValue: 0xFF0277BD);
    final tempDir = Directory.systemTemp.createTempSync('gdrive_restore_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final validZip = await tester.runAsync(() => BackupService.buildBackupZip([card]));
    final stagedValid = File('${tempDir.path}/valid_backup.zip')
      ..writeAsBytesSync(validZip!);

    final pkgExport = await tester.runAsync(() => CardPackageService.exportCardsToFile(
          itemsToExport: [card],
          outputDir: tempDir,
          packageName: 'Water',
        ));

    await GoogleDriveBackupService.setConnectedEmail('parent@gmail.com');

    var useCardPkg = false;
    List<int>? restoredBytes;

    mockHandler = (call) {
      switch (call.method) {
        case 'authorizeDriveAppData':
          return {'status': 'authorized'};
        case 'listCloudBackups':
          return {
            'status': 'ok',
            'files': [
              {
                'id': 'f_latest',
                'name': 'SimpleAAC_Backup_2026-12-05_010000.zip',
                'sizeBytes': validZip.length,
                'md5Checksum': 'abc',
                'modifiedTime': '2026-12-05T01:00:00Z',
                'cardCount': 1,
                'folderCount': 0,
              },
            ],
          };
        case 'downloadBackup':
          return {
            'status': 'downloaded',
            'filePath': useCardPkg ? pkgExport!.packageFile.path : stagedValid.path,
            'sizeBytes': useCardPkg
                ? pkgExport!.packageFile.lengthSync()
                : stagedValid.lengthSync(),
          };
      }
      return null;
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: GoogleDriveBackupPage(
          language: 'en',
          cardCount: 1,
          folderCount: 0,
          onBuildBackupZip: () async => validZip,
          onApplyFullRestore: (bytes) async {
            restoredBytes = bytes;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Test 1: valid full backup hands off to onApplyFullRestore
    await tester.tap(find.byKey(const ValueKey('gdrive_restore_btn')));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      if (restoredBytes != null) break;
    }
    expect(restoredBytes, isNotNull);
    expect(restoredBytes!.length, validZip.length);

    // Test 2: .simpleaac.zip card package is rejected safely
    useCardPkg = true;
    restoredBytes = null;
    await tester.tap(find.byKey(const ValueKey('gdrive_restore_btn')));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      if (find.text('Invalid or incompatible backup').evaluate().isNotEmpty) {
        break;
      }
    }
    expect(restoredBytes, isNull);
    expect(find.text('Invalid or incompatible backup'), findsOneWidget);
  });

  testWidgets('HomeDrawer displays single Google Drive Backup entry in Light and Dark modes', (tester) async {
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
              onOpenGoogleDriveBackup: () {},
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
        find.text('Google Drive Backup'),
        150,
        scrollable: scrollable,
      );
      expect(find.text('Google Drive Backup'), findsOneWidget);
    }
  });
}
