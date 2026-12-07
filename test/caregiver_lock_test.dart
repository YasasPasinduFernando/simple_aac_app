import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_aac_app/services/caregiver_lock_service.dart';
import 'package:simple_aac_app/widgets/caregiver_lock_dialogs.dart';
import 'package:simple_aac_app/utils/tutorial_strings.dart';
import 'package:simple_aac_app/widgets/home_drawer.dart';
import 'package:simple_aac_app/widgets/tutorial/mini_guides_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CaregiverLockService.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('aac_auth'), (MethodCall methodCall) async {
      if (methodCall.method == 'isDeviceSecure') {
        return false;
      }
      if (methodCall.method == 'authenticate') {
        return {'success': false, 'reason': 'fallback'};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('aac_auth'), null);
  });

  group('CaregiverLockService Tests', () {
    test('Defaults to disabled and persists toggle state', () async {
      final service = CaregiverLockService.instance;
      await service.init();
      expect(service.isEnabled, isFalse);

      await service.setEnabled(true);
      expect(service.isEnabled, isTrue);

      CaregiverLockService.resetForTesting();
      final reloaded = CaregiverLockService.instance;
      await reloaded.init();
      expect(reloaded.isEnabled, isTrue);
    });

    testWidgets('authenticate returns true immediately when lock is disabled', (tester) async {
      final service = CaregiverLockService.instance;
      await service.init();
      await service.setEnabled(false);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              return ElevatedButton(
                onPressed: () async {
                  final ok = await service.authenticate(ctx);
                  expect(ok, isTrue);
                },
                child: const Text('Auth'),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Auth'));
      await tester.pumpAndSettle();
    });

    testWidgets('authenticate prompts for custom PIN keypad without TextField/IME and validates input', (tester) async {
      final service = CaregiverLockService.instance;
      await service.init();
      await service.setEnabled(true);
      await service.setFallbackPin('0321');

      bool? authResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                return ElevatedButton(
                  onPressed: () async {
                    authResult = await service.authenticate(
                      ctx,
                      title: 'Caregiver Verification',
                      reason: 'Confirm phone lock to continue',
                    );
                  },
                  child: const Text('Trigger Auth'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Auth'));
      await tester.pumpAndSettle();

      expect(find.text('Caregiver Verification'), findsOneWidget);
      expect(find.text('Enter your Simple AAC caregiver PIN.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const ValueKey('caregiver_pin_submit_btn')), findsNothing);

      // Enter wrong PIN via keypad (auto-submits on 4th digit)
      for (final d in ['9', '9', '9', '9']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);
      expect(authResult, isNull);

      // Test Clear & Backspace + leading-zero PIN 0321 (auto-submits on 4th digit)
      await tester.tap(find.byKey(const ValueKey('caregiver_key_1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('caregiver_key_clear')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('caregiver_key_0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('caregiver_key_9')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('caregiver_key_backspace')));
      await tester.pump();
      for (final d in ['3', '2', '1']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(authResult, isTrue);
      expect(find.text('Caregiver Verification'), findsNothing);
    });
  });

  group('HomeDrawer Caregiver Lock Split Row', () {
    testWidgets('HomeDrawer exposes independent Manage and Switch touch targets', (tester) async {
      bool toggleValue = false;
      bool manageTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeDrawer(
              selectedCategory: 'All',
              currentLanguageLabel: 'English',
              gridColumns: 2,
              visibleCardsLabel: 'All cards',
              isEditMode: false,
              showTtsInput: true,
              orientationLabel: 'Portrait',
              fullScreen: false,
              headerColor: Colors.blue,
              headerTextColor: Colors.white,
              hideTtsText: false,
              useImageOverlayLabel: false,
              applyTextColorToCards: false,
              isDarkMode: false,
              isColorBlindMode: false,
              primaryColorSwatch: Colors.blue,
              textColorSwatch: Colors.white,
              backgroundColorSwatch: Colors.white,
              cardTextColorSwatch: Colors.black,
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
              onResetSettings: () {},
              onShowAbout: () {},
              isCaregiverLockEnabled: false,
              caregiverLockSubtitle: 'Off · Tap to set up',
              onManageCaregiverLock: () {
                manageTapped = true;
              },
              onToggleCaregiverLock: (val) {
                toggleValue = val;
              },
            ),
          ),
        ),
      );

      expect(find.text('Caregiver Lock'), findsOneWidget);
      expect(find.text('Off · Tap to set up'), findsOneWidget);

      // Tapping left management area does NOT toggle switch
      await tester.tap(find.byKey(const ValueKey('caregiver_lock_manage_btn')));
      await tester.pumpAndSettle();
      expect(manageTapped, isTrue);
      expect(toggleValue, isFalse);

      // Tapping right switch toggles without triggering manage
      manageTapped = false;
      await tester.tap(find.byKey(const ValueKey('caregiver_lock_switch')));
      await tester.pumpAndSettle();
      expect(toggleValue, isTrue);
      expect(manageTapped, isFalse);
    });
  });

  group('CaregiverLock v2.0.1 Auth, Recovery, Migration & Landscape', () {
    testWidgets('First-time enable with no screen lock offers Setup or Custom PIN without silent 1234', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('aac_auth'), (call) async {
        if (call.method == 'isDeviceSecure') return false;
        return {'success': false, 'reason': 'no_device_lock'};
      });

      final service = CaregiverLockService.instance;
      await service.init();
      expect(service.authMode, CaregiverAuthMode.none);

      bool toggled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  toggled = await service.handleSwitchToggle(ctx, true);
                },
                child: const Text('Enable'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(find.text('Enable Caregiver Lock'), findsOneWidget);

      // Choose Use screen lock on unsecured device -> No screen lock set
      await tester.tap(find.byKey(const ValueKey('caregiver_choice_screen_lock')));
      await tester.pumpAndSettle();
      expect(find.text('No screen lock set'), findsOneWidget);

      // Choose Use app PIN instead -> Create & Confirm 4-digit PIN
      await tester.tap(find.byKey(const ValueKey('caregiver_use_app_pin_instead_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Create Caregiver PIN'), findsOneWidget);
      for (final d in ['2', '4', '6', '8']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // Mismatch check first
      expect(find.text('Confirm Caregiver PIN'), findsOneWidget);
      for (final d in ['1', '1', '1', '1']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('PINs do not match. Try again.'), findsOneWidget);

      // Match
      for (final d in ['2', '4', '6', '8']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(toggled, isTrue);
      expect(service.isEnabled, isTrue);
      expect(service.authMode, CaregiverAuthMode.customPin);
      expect(service.verifyCustomPin('1234'), isFalse);
      expect(service.verifyCustomPin('2468'), isTrue);
    });

    testWidgets('Forgot PIN resets via device auth and does NOT auto-execute blocked action', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('aac_auth'), (call) async {
        if (call.method == 'isDeviceSecure') return true;
        if (call.method == 'authenticate') return {'success': true};
        return null;
      });

      final service = CaregiverLockService.instance;
      await service.init();
      await service.setFallbackPin('2468');
      await service.setEnabled(true);

      bool? actionAllowed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  actionAllowed = await service.authenticate(ctx, title: 'Restore backup');
                },
                child: const Text('Restore'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('caregiver_pin_forgot_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Reset caregiver PIN'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('caregiver_forgot_continue_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Create Caregiver PIN'), findsOneWidget);

      for (final d in ['1', '3', '5', '7']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      for (final d in ['1', '3', '5', '7']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(actionAllowed, isFalse);
      expect(service.verifyCustomPin('1357'), isTrue);
      expect(service.verifyCustomPin('2468'), isFalse);
    });

    test('Legacy migration hashes plaintext PIN and flags unambiguous legacy 1234 only', () async {
      SharedPreferences.setMockInitialValues({
        CaregiverLockService.prefEnabled: true,
        CaregiverLockService.prefFallbackPin: '98765',
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('aac_auth'), (call) async => false);

      final service = CaregiverLockService.instance;
      await service.init();
      expect(service.isEnabled, isTrue);
      expect(service.authMode, CaregiverAuthMode.customPin);
      expect(service.pinLength, 5);
      expect(service.hasLegacyDefaultNotice, isFalse);
      expect(service.verifyCustomPin('98765'), isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CaregiverLockService.prefFallbackPin), isNull);

      // Unambiguous legacy default case: enabled=true, no fallbackPin, no screen lock
      CaregiverLockService.resetForTesting();
      SharedPreferences.setMockInitialValues({
        CaregiverLockService.prefEnabled: true,
      });
      final legacySvc = CaregiverLockService.instance;
      await legacySvc.init();
      expect(legacySvc.authMode, CaregiverAuthMode.customPin);
      expect(legacySvc.hasLegacyDefaultNotice, isTrue);
      expect(legacySvc.verifyCustomPin('1234'), isTrue);
    });

    testWidgets('Keypad renders without overflow in 640x360 landscape at 1.3x text scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(640, 360),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: CaregiverPinKeypadDialog(
                title: 'Restore backup',
                subtitle: 'Enter your Simple AAC caregiver PIN.',
                showForgotPin: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Restore backup'), findsOneWidget);
      expect(find.byKey(const ValueKey('caregiver_key_5')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('MiniGuidesDialog & TutorialStrings', () {
    testWidgets('MiniGuidesDialog renders updated Caregiver Lock guide title and descriptions', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MiniGuidesDialog(language: 'en'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Caregiver Lock & Biometrics'), findsOneWidget);
      expect(find.textContaining('fingerprint, face unlock, pattern'), findsOneWidget);
      expect(find.text('Finish'), findsOneWidget);
    });

    test('Trilingual Caregiver Lock guide strings are populated across En, Si, Ta', () {
      expect(TutorialStrings.getPinGuideTitle('en'), equals('Caregiver Lock & Biometrics'));
      expect(TutorialStrings.getPinGuideTitle('si'), contains('Caregiver Lock'));
      expect(TutorialStrings.getPinGuideTitle('ta'), contains('Caregiver Lock'));

      expect(TutorialStrings.getPinGuideDesc('en'), contains('fingerprint, face unlock, pattern'));
      expect(TutorialStrings.getPinGuideDesc('si'), contains('Fingerprint, Face unlock, Pattern'));
      expect(TutorialStrings.getPinGuideDesc('ta'), contains('கைரேகை'));
    });

    testWidgets(
        'No-screen-lock Forgot PIN: returning from Settings without lock or canceling OS auth preserves old PIN',
        (tester) async {
      bool deviceSecure = false;
      bool openedSettings = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('aac_auth'),
              (call) async {
        if (call.method == 'isDeviceSecure') return deviceSecure;
        if (call.method == 'openSecuritySettings') {
          openedSettings = true;
          return true;
        }
        if (call.method == 'authenticate') {
          return {'success': false, 'reason': 'canceled'};
        }
        return null;
      });

      final service = CaregiverLockService.instance;
      await service.init();
      await service.setFallbackPin('2468');
      await service.setEnabled(true);

      bool recovered = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  recovered = await service.runForgotPinRecovery(ctx);
                },
                child: const Text('Recover'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Recover'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('caregiver_forgot_continue_btn')));
      await tester.pumpAndSettle();

      expect(
        find.text('Set up a screen lock to reset your caregiver PIN'),
        findsOneWidget,
      );
      await tester.tap(
          find.byKey(const ValueKey('caregiver_setup_screen_lock_btn')));
      await tester.pumpAndSettle();
      expect(openedSettings, isTrue);

      // Simulate returning from Settings WITHOUT setting a screen lock
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        find.text('Set up a screen lock to reset your caregiver PIN'),
        findsOneWidget,
      );

      // Cancel preserves existing PIN and protection
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(recovered, isFalse);
      expect(service.isEnabled, isTrue);
      expect(service.verifyCustomPin('2468'), isTrue);
    });

    testWidgets(
        'Management sheet while OFF preserves OFF state when configuring custom PIN',
        (tester) async {
      final service = CaregiverLockService.instance;
      await service.init();
      expect(service.isEnabled, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => service.openManagementSheet(ctx),
                child: const Text('Manage'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      expect(find.text('Manage Caregiver Lock'), findsOneWidget);
      expect(find.text('OFF'), findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey('caregiver_manage_custom_pin_btn')));
      await tester.pumpAndSettle();
      for (final d in ['4', '5', '6', '7']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      for (final d in ['4', '5', '6', '7']) {
        await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // Still inside Management sheet, still OFF
      expect(find.text('Manage Caregiver Lock'), findsOneWidget);
      expect(service.isEnabled, isFalse);
      expect(service.authMode, CaregiverAuthMode.customPin);
      expect(service.verifyCustomPin('4567'), isTrue);

      await tester.ensureVisible(
          find.byKey(const ValueKey('caregiver_manage_done_btn')));
      await tester.tap(find.byKey(const ValueKey('caregiver_manage_done_btn')));
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Auto-submit prevents duplicate submissions during async validation and preserves legacy non-4-digit button',
      (tester) async {
        int validationCalls = 0;
        final completer = Completer<String?>();
        String? poppedPin;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  poppedPin = await showDialog<String>(
                    context: ctx,
                    barrierDismissible: false,
                    builder: (_) => CaregiverPinKeypadDialog(
                      title: 'Caregiver Verification',
                      subtitle: 'Enter your Simple AAC caregiver PIN.',
                      onValidatePin: (pin) {
                        validationCalls++;
                        return completer.future;
                      },
                    ),
                  );
                },
                child: const Text('Open4'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open4'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('caregiver_pin_submit_btn')), findsNothing);

        for (final d in ['1', '2', '3', '4']) {
          await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
          await tester.pump();
        }
        // Extra rapid taps while in flight must be ignored
        await tester.tap(find.byKey(const ValueKey('caregiver_key_5')));
        await tester.tap(find.byKey(const ValueKey('caregiver_pin_cancel_btn')));
        await tester.pump();
        expect(validationCalls, 1);

        completer.complete(null);
        await tester.pumpAndSettle();
        expect(poppedPin, '1234');

        // Legacy 6-digit PIN preserves explicit submit button
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: CaregiverPinKeypadDialog(
                title: 'Legacy PIN',
                subtitle: 'Enter 6-digit PIN.',
                pinLength: 6,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('caregiver_pin_submit_btn')), findsOneWidget);
      },
    );

    testWidgets(
      'Incorrect PIN clears entry without resizing dialog and respects reduced motion',
      (tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(411, 891),
              disableAnimations: true,
            ),
            child: MaterialApp(
              home: Scaffold(
                body: CaregiverPinKeypadDialog(
                  title: 'Caregiver Verification',
                  subtitle: 'Enter your Simple AAC caregiver PIN.',
                  onValidatePin: (_) async => 'Incorrect PIN. Try again.',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final initialHeight = tester.getSize(find.byType(Dialog)).height;
        expect(find.byKey(const ValueKey('caregiver_pin_error_slot')), findsOneWidget);

        for (final d in ['9', '8', '7', '6']) {
          await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);
        expect(tester.getSize(find.byType(Dialog)).height, equals(initialHeight));
        // Cleared so user can immediately enter another 4 digits
        expect(find.bySemanticsLabel('PIN entry, 0 of 4 digits entered'), findsOneWidget);
      },
    );

    testWidgets(
      'Five failed PIN attempts trigger 30s live cooldown, disable keypad, keep Cancel/Forgot PIN, and persist across restart',
      (tester) async {
        final service = CaregiverLockService.instance;
        await service.init();
        await service.setFallbackPin('0321');
        await service.setEnabled(true);

        Future<void> openPrompt(BuildContext ctx) async {
          await service.authenticate(ctx, title: 'Edit Mode');
        }

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => openPrompt(ctx),
                  child: const Text('Unlock'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Unlock'));
        await tester.pumpAndSettle();

        // Fail 5 times
        for (var attempt = 0; attempt < 5; attempt++) {
          for (final d in ['9', '9', '9', '9']) {
            await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
            await tester.pump();
          }
          await tester.pumpAndSettle();
        }

        expect(find.textContaining('Try again in 30s.'), findsOneWidget);
        // All digits, Clear, Backspace disabled; Cancel and Forgot PIN remain enabled
        for (final keyId in ['0', '1', '5', '9', 'clear', 'backspace']) {
          final btn = tester.widget<FilledButton>(
            find.byKey(ValueKey('caregiver_key_$keyId')),
          );
          expect(btn.onPressed, isNull);
        }
        expect(
          tester
              .widget<TextButton>(
                find.byKey(const ValueKey('caregiver_pin_cancel_btn')),
              )
              .onPressed,
          isNotNull,
        );
        expect(
          tester
              .widget<TextButton>(
                find.byKey(const ValueKey('caregiver_pin_forgot_btn')),
              )
              .onPressed,
          isNotNull,
        );

        // Dismiss dialog & simulate app restart: cooldown must still be active
        await tester.tap(find.byKey(const ValueKey('caregiver_pin_cancel_btn')));
        await tester.pumpAndSettle();

        CaregiverLockService.resetForTesting();
        final restartedService = CaregiverLockService.instance;
        await restartedService.init();
        expect(restartedService.activeCooldownUntil, isNotNull);

        // Also verify live countdown expiration restores keypad availability
        final shortUntil = DateTime.now().add(const Duration(seconds: 2));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CaregiverPinKeypadDialog(
                title: 'Caregiver Verification',
                subtitle: 'Enter your Simple AAC caregiver PIN.',
                initialCooldownUntil: shortUntil,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('Try again in 2s.'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('caregiver_key_1')))
              .onPressed,
          isNull,
        );

        // Wait past 2s and tick timer
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2200)),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(find.textContaining('Try again in'), findsNothing);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('caregiver_key_1')))
              .onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'Pinned Board Unlock auto-dismisses after 4s inactivity, resets on keypad interaction, dismisses on outside tap, and preserves cooldown',
      (tester) async {
        final service = CaregiverLockService.instance;
        await service.init();
        await service.setFallbackPin('0321');
        await service.setEnabled(true);

        bool? unlockResult;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () async {
                    unlockResult = await service.authenticate(
                      ctx,
                      title: 'Unlock Board',
                      autoDismissOnInactivity: true,
                    );
                  },
                  child: const Text('PinnedButton'),
                ),
              ),
            ),
          ),
        );

        // 1. Auto-dismisses after 4s of inactivity
        await tester.tap(find.text('PinnedButton'));
        await tester.pumpAndSettle();
        expect(find.text('Unlock Board'), findsOneWidget);

        // Tap a digit at 2s -> resets 4s timer
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(find.byKey(const ValueKey('caregiver_key_1')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        // Still open at 4s total because interaction reset timer at t=2s
        expect(find.text('Unlock Board'), findsOneWidget);

        // Wait remaining 2s + fade-out
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Unlock Board'), findsNothing);
        expect(unlockResult, isFalse);

        // 2. Outside tap dismisses immediately without unlocking
        unlockResult = null;
        await tester.tap(find.text('PinnedButton'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('Unlock Board'), findsNothing);
        expect(unlockResult, isFalse);

        // 3. During 30s cooldown, dialog still auto-dismisses after 4s without clearing cooldown
        unlockResult = null;
        await tester.tap(find.text('PinnedButton'));
        await tester.pumpAndSettle();
        for (var attempt = 0; attempt < 5; attempt++) {
          for (final d in ['9', '9', '9', '9']) {
            await tester.tap(find.byKey(ValueKey('caregiver_key_$d')));
            await tester.pump();
          }
          await tester.pumpAndSettle();
        }
        expect(service.activeCooldownUntil, isNotNull);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Unlock Board'), findsNothing);
        expect(unlockResult, isFalse);
        expect(service.activeCooldownUntil, isNotNull);
      },
    );

    testWidgets(
      'Normal caregiver auth (autoDismissOnInactivity=false) does NOT auto-dismiss or dismiss on outside tap',
      (tester) async {
        final service = CaregiverLockService.instance;
        await service.init();
        await service.setFallbackPin('0321');
        await service.setEnabled(true);

        bool? authResult;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () async {
                    authResult = await service.authenticate(
                      ctx,
                      title: 'Edit Mode',
                    );
                  },
                  child: const Text('EditModeBtn'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('EditModeBtn'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Mode'), findsOneWidget);

        await tester.pump(const Duration(seconds: 6));
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.text('Edit Mode'), findsOneWidget);
        expect(authResult, isNull);
      },
    );
  });
}
