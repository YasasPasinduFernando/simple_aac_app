import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:simple_aac_app/services/nearby_sharing_service.dart';
import 'package:simple_aac_app/widgets/nearby_transfer_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    NearbySharingService.environmentCheckOverride = null;
  });

  testWidgets('NearbyTransferDialog shows GMS fallback message when Play Services is absent', (tester) async {
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: false,
          isBluetoothEnabled: true,
          isWifiEnabled: true,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
        );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NearbyTransferDialog(
            isSender: false,
            title: 'Receive Nearby',
            subtitle: 'Test',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Google Play Services is required'),
      findsOneWidget,
    );
  });

  testWidgets('NearbyTransferDialog shows Bluetooth/Wi-Fi guidance when radios are disabled', (tester) async {
    NearbySharingService.environmentCheckOverride = () async =>
        const NearbyEnvironmentStatus(
          hasGms: true,
          isBluetoothEnabled: false,
          isWifiEnabled: false,
          hasPermissions: true,
          missingPermissions: [],
          sdkInt: 34,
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

    expect(
      find.textContaining('turn ON both Bluetooth and Wi-Fi'),
      findsOneWidget,
    );
    expect(find.text('Retry Check'), findsOneWidget);
  });
}
