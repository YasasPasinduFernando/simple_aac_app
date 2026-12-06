import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/services/card_package_service.dart';
import 'package:simple_aac_app/services/nearby_sharing_service.dart';
import 'package:simple_aac_app/widgets/import_package_dialog.dart';
import 'package:simple_aac_app/widgets/nearby_transfer_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('aac_nearby');
  final List<MethodCall> methodCalls = [];

  setUp(() {
    methodCalls.clear();
    NearbySharingService.isSupportedPlatformOverride = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      methodCalls.add(call);
      return true;
    });
  });

  tearDown(() {
    NearbySharingService.isSupportedPlatformOverride = null;
    NearbySharingService.environmentCheckOverride = null;
    NearbyTransferDialog.eventsOverride = null;
    NearbyTransferDialog.scanTimeout = const Duration(seconds: 20);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets(
      'NearbyTransferDialog shows GMS fallback when Play Services is absent',
      (tester) async {
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: false,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
        );

    var fallbackCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: true,
            filePathToSend: '/tmp/test.simpleaac.zip',
            title: 'Share Nearby',
            subtitle: 'Test',
            onFallbackShareAsFile: () => fallbackCalled = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nearby sharing unavailable'), findsOneWidget);
    expect(find.textContaining('Google Play Services is required'),
        findsOneWidget);
    await tester.tap(find.text('Use file sharing instead'));
    await tester.pumpAndSettle();
    expect(fallbackCalled, isTrue);
  });

  testWidgets(
      'NearbyTransferDialog shows structured readiness checklist for Android 7 Location OFF, BT OFF, and permanently denied permissions',
      (tester) async {
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: false,
          isWifiEnabled: false,
          isLocationRequired: true,
          isLocationEnabled: false,
          hasPermissions: false,
          missingPermissions: ['android.permission.ACCESS_FINE_LOCATION'],
          permissionState: NearbyPermissionState.permanentlyDenied,
          sdkInt: 25,
        );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: true,
            filePathToSend: '/tmp/test.simpleaac.zip',
            title: 'Share Nearby',
            subtitle: 'Test',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Check your connection'), findsOneWidget);
    expect(find.text('Bluetooth'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
    expect(find.text('Wi-Fi'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Required on this phone'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);

    await tester.ensureVisible(find.text('Open Settings'));
    await tester.tap(find.text('Open Settings'));
    await tester.pump();
    expect(
      methodCalls.any((c) => c.method == 'openAppSettings'),
      isTrue,
    );
  });

  testWidgets(
      'Sender discovery lists duplicate model names distinctly and handles bounded scan timeout',
      (tester) async {
    final controller = StreamController<NearbyEvent>.broadcast();
    NearbyTransferDialog.eventsOverride = controller.stream;
    NearbyTransferDialog.scanTimeout = const Duration(milliseconds: 500);
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
          sessionDeviceName: 'Samsung A34 · 1234',
        );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: true,
            filePathToSend: '/tmp/test.simpleaac.zip',
            title: 'Share Nearby',
            subtitle: 'Animals',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Devices nearby'), findsOneWidget);
    // Wait for bounded timeout -> empty state
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.text('No devices found'), findsOneWidget);

    // Tap Scan again and emit two devices with identical model names
    await tester.ensureVisible(find.text('Scan again'));
    await tester.tap(find.text('Scan again'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('Devices nearby'), findsOneWidget);
    controller.add(const NearbyEvent(
      type: 'endpointFound',
      data: {'endpointId': 'ep_1', 'endpointName': 'Samsung A34 · 4821'},
    ));
    controller.add(const NearbyEvent(
      type: 'endpointFound',
      data: {'endpointId': 'ep_2', 'endpointName': 'Samsung A34 · 4821'},
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('2 found'), findsOneWidget);
    expect(find.text('Samsung A34 · 4821'), findsNWidgets(2));
    await controller.close();
  });

  testWidgets(
      'Auth code verification, offer consent, transfer progress, and completion distinguish sent vs imported',
      (tester) async {
    final controller = StreamController<NearbyEvent>.broadcast();
    NearbyTransferDialog.eventsOverride = controller.stream;
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
          sessionDeviceName: 'Samsung A34 · 4821',
        );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: true,
            filePathToSend: '/tmp/test.simpleaac.zip',
            title: 'Share Nearby',
            subtitle: 'Animals',
            offer: NearbyTransferOffer(
              endpointId: '',
              title: 'Animals',
              packageType: 'folder',
              cardCount: 12,
              folderCount: 1,
              mediaCount: 10,
              sizeBytes: 2400000,
              formatVersion: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Connection initiated -> matching digits
    controller.add(const NearbyEvent(
      type: 'connectionInitiated',
      data: {
        'endpointId': 'ep_1',
        'endpointName': 'Caregiver Phone · 7315',
        'authDigits': '8219',
      },
    ));
    await tester.pump();
    expect(find.text('Do the codes match?'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);

    await tester.tap(find.text('Codes match'));
    await tester.pump();
    expect(methodCalls.any((c) => c.method == 'acceptConnection'), isTrue);

    // Connected -> waiting for receiver consent
    controller.add(const NearbyEvent(type: 'connected', data: {'endpointId': 'ep_1'}));
    await tester.pump();
    expect(find.textContaining('Waiting for the receiving phone'), findsOneWidget);

    // Offer accepted + progress
    controller.add(const NearbyEvent(type: 'offerAccepted', data: {'endpointId': 'ep_1'}));
    controller.add(const NearbyEvent(
      type: 'transferProgress',
      data: {'bytesTransferred': 1200000, 'totalBytes': 2400000},
    ));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);

    // Send completed
    controller.add(const NearbyEvent(type: 'sendCompleted', data: {}));
    await tester.pump();
    expect(find.text('Sent successfully'), findsOneWidget);
    expect(find.textContaining('Sent does not mean imported'), findsOneWidget);
    await controller.close();
  });

  testWidgets(
      'Receiver offer consent UI displays bounded metadata and calls respondToOffer',
      (tester) async {
    final controller = StreamController<NearbyEvent>.broadcast();
    NearbyTransferDialog.eventsOverride = controller.stream;
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
          sessionDeviceName: 'Caregiver Phone · 7315',
        );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: NearbyTransferDialog(
            isSender: false,
            title: 'Receive Nearby',
            subtitle: 'Test',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Caregiver Phone · 7315'), findsOneWidget);

    controller.add(const NearbyEvent(
      type: 'connectionInitiated',
      data: {
        'endpointId': 'ep_sender',
        'endpointName': 'Samsung A34 · 4821',
        'authDigits': '4412',
      },
    ));
    await tester.pump();
    await tester.tap(find.text('Codes match'));
    await tester.pump();

    controller.add(const NearbyEvent(
      type: 'transferOffer',
      data: {
        'endpointId': 'ep_sender',
        'title': 'Animals',
        'packageType': 'folder',
        'cardCount': 12,
        'folderCount': 1,
        'mediaCount': 10,
        'sizeBytes': 2400000,
        'formatVersion': 1,
      },
    ));
    await tester.pump();
    expect(find.text('Accept incoming content?'), findsOneWidget);
    expect(find.text('Animals'), findsOneWidget);
    await tester.tap(find.text('Accept & receive'));
    await tester.pump();
    expect(
      methodCalls.any((c) => c.method == 'respondToOffer'),
      isTrue,
    );
    await controller.close();
  });

  test('NearbyErrorMapper maps SDK status codes to structured caregiver messages', () {
    final rejected = NearbyErrorMapper.fromEvent(null, statusCode: 8004);
    expect(rejected.kind, NearbyErrorKind.connectionRejected);
    expect(rejected.title, 'Connection declined');

    final radio = NearbyErrorMapper.fromEvent(null, statusCode: 8007);
    expect(radio.kind, NearbyErrorKind.radioFailure);
    expect(radio.tips, isNotEmpty);

    final missingPerm = NearbyErrorMapper.fromEvent(null, statusCode: 8034);
    expect(missingPerm.kind, NearbyErrorKind.missingPermission);

    final stale = NearbyErrorMapper.fromEvent(null, statusCode: 8012);
    expect(stale.kind, NearbyErrorKind.staleEndpoint);
  });

  testWidgets(
      'ImportPackageDialog destination picker searches nested folders with breadcrumbs and fits 320dp at 200% text scale',
      (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('nearby_import_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final nestedFolder = AACCard(
      id: 'folder_pets',
      label: 'Pets',
      colorValue: 0xFF0277BD,
      type: 'folder',
      subCards: [],
    );
    final rootFolder = AACCard(
      id: 'folder_animals',
      label: 'Animals',
      colorValue: 0xFF0277BD,
      type: 'folder',
      subCards: [nestedFolder],
    );
    final incomingCard = AACCard(
      id: 'c_dog',
      label: 'Dog',
      colorValue: 0xFF0277BD,
    );

    final preview = CardPackagePreview(
      packageName: 'Dog.simpleaac.zip',
      packageId: 'pkg_dog_1',
      formatVersion: 1,
      stagingDirPath: tempDir.path,
      rootCards: [incomingCard],
      assetFallbacks: const {},
      assetHashes: const {},
      mediaChecksums: const {},
      rootItemCount: 1,
      totalCardCount: 1,
      totalFolderCount: 0,
      mediaCount: 0,
      estimatedBytes: 2048,
      duplicateCount: 0,
      newCardCount: 1,
    );

    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: Scaffold(
            body: ImportPackageDialog(
              preview: preview,
              currentCards: [rootFolder],
              language: 'en',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.ensureVisible(
        find.byKey(const ValueKey('import_pkg_choose_dest_btn')));
    await tester.tap(find.byKey(const ValueKey('import_pkg_choose_dest_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Where should it go?'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('import_pkg_folder_search')), 'Pets');
    await tester.pump();

    expect(find.text('Home / Animals / Pets'), findsOneWidget);
    await tester.ensureVisible(find.text('Home / Animals / Pets'));
    await tester.tap(find.text('Home / Animals / Pets'));
    await tester.pump();

    await tester.ensureVisible(
        find.byKey(const ValueKey('import_pkg_use_dest_btn')));
    await tester.tap(find.byKey(const ValueKey('import_pkg_use_dest_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Home / Animals / Pets'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Scan again keeps Devices nearby visible without flashing readiness check and blocks duplicate rescans',
      (tester) async {
    final controller = StreamController<NearbyEvent>.broadcast();
    NearbyTransferDialog.eventsOverride = controller.stream;

    var envCalls = 0;
    Completer<NearbyEnvironmentStatus>? pendingEnv;
    const readyStatus = NearbyEnvironmentStatus(
      hasGms: true,
      isBluetoothEnabled: true,
      isWifiEnabled: true,
      hasPermissions: true,
      missingPermissions: [],
      sdkInt: 34,
      sessionDeviceName: 'Samsung A34 · 4821',
    );
    NearbySharingService.environmentCheckOverride = () {
      envCalls++;
      if (envCalls == 1) {
        return Future.value(readyStatus);
      }
      pendingEnv = Completer<NearbyEnvironmentStatus>();
      return pendingEnv!.future;
    };

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: true,
            filePathToSend: '/tmp/test.simpleaac.zip',
            title: 'Share Nearby',
            subtitle: 'Animals',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Devices nearby'), findsOneWidget);
    expect(find.text('Checking device readiness...'), findsNothing);
    final initialDiscoveries =
        methodCalls.where((c) => c.method == 'startDiscovery').length;
    expect(initialDiscoveries, 1);

    // Tap Scan again: dialog must remain on Devices nearby while checkEnvironment is pending.
    await tester.ensureVisible(find.text('Scan again'));
    await tester.tap(find.text('Scan again'));
    await tester.pump();

    expect(find.text('Devices nearby'), findsOneWidget);
    expect(find.text('Checking device readiness...'), findsNothing);

    // Rapid duplicate tap while rescanning must be ignored.
    await tester.tap(find.text('Scan again'), warnIfMissed: false);
    await tester.pump();
    expect(envCalls, 2);

    pendingEnv!.complete(readyStatus);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Devices nearby'), findsOneWidget);
    expect(find.text('Checking device readiness...'), findsNothing);
    expect(
      methodCalls.where((c) => c.method == 'startDiscovery').length,
      2,
    );
    await controller.close();
  });

  testWidgets(
      'Scan again still surfaces setup guidance if Bluetooth becomes disabled and ignores late callback after Cancel',
      (tester) async {
    final controller = StreamController<NearbyEvent>.broadcast();
    NearbyTransferDialog.eventsOverride = controller.stream;

    var envCalls = 0;
    Completer<NearbyEnvironmentStatus>? pendingEnv;
    NearbySharingService.environmentCheckOverride = () {
      envCalls++;
      if (envCalls == 1) {
        return Future.value(const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
          sessionDeviceName: 'Samsung A34 · 4821',
        ));
      }
      if (envCalls == 2) {
        return Future.value(const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: false,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
          sessionDeviceName: 'Samsung A34 · 4821',
        ));
      }
      pendingEnv = Completer<NearbyEnvironmentStatus>();
      return pendingEnv!.future;
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => const NearbyTransferDialog(
                  isSender: true,
                  filePathToSend: '/tmp/test.simpleaac.zip',
                  title: 'Share Nearby',
                  subtitle: 'Animals',
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // Rescan when Bluetooth is off -> must surface setup guidance honestly.
    await tester.ensureVisible(find.text('Scan again'));
    await tester.tap(find.text('Scan again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Turn on'), findsOneWidget);

    // Re-enable readiness, continue to discovery, then cancel while rescan is pending.
    NearbySharingService.environmentCheckOverride = () {
      pendingEnv = Completer<NearbyEnvironmentStatus>();
      return pendingEnv!.future;
    };
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Devices nearby'), findsNothing);
    await controller.close();
  });
}
