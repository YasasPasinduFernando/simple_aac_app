import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/caregiver_lock_dialogs.dart';

enum CaregiverAuthMode {
  none,
  screenLock,
  customPin,
}

/// Service managing Caregiver Lock protection (Android screen lock or
/// separate 4-digit Simple AAC custom PIN) with safe legacy migration
/// and device-credential PIN recovery.
class CaregiverLockService {
  static const String prefEnabled = 'pref_caregiver_lock_enabled';
  static const String prefFallbackPin = 'pref_caregiver_fallback_pin';
  static const String prefAuthMode = 'pref_caregiver_auth_mode';
  static const String prefPinHash = 'pref_caregiver_pin_hash';
  static const String prefPinSalt = 'pref_caregiver_pin_salt';
  static const String prefPinLength = 'pref_caregiver_pin_length';
  static const String prefLegacyDefaultNotice =
      'pref_caregiver_legacy_default_notice';
  static const String prefCooldownUntilMs =
      'pref_caregiver_pin_cooldown_until_ms';
  static const String prefFailedAttempts =
      'pref_caregiver_pin_failed_attempts';
  static const String defaultFallbackPin = '1234';

  static const int _hashIterations = 6000;
  static const int _maxAttemptsBeforeCooldown = 5;
  static const Duration _cooldownDuration = Duration(seconds: 30);

  static const MethodChannel _channel = MethodChannel('aac_auth');

  static CaregiverLockService? _instance;
  static CaregiverLockService get instance =>
      _instance ??= CaregiverLockService._();

  static void resetForTesting() {
    _instance = null;
  }

  CaregiverLockService._();

  bool _isEnabled = false;
  CaregiverAuthMode _mode = CaregiverAuthMode.none;
  String? _pinHash;
  String? _pinSalt;
  int _pinLength = 4;
  bool _legacyDefaultNotice = false;
  int _failedAttempts = 0;
  DateTime? _cooldownUntil;
  String _language = 'en';

  bool get isEnabled => _isEnabled;
  CaregiverAuthMode get authMode => _mode;
  bool get hasCustomPin => _pinHash != null && _pinSalt != null;
  int get pinLength => _pinLength;
  bool get hasLegacyDefaultNotice => _legacyDefaultNotice;

  /// Returns the active cooldown end timestamp if still in the future.
  DateTime? get activeCooldownUntil {
    final until = _cooldownUntil;
    if (until == null) return null;
    final now = DateTime.now();
    if (!now.isBefore(until)) {
      _cooldownUntil = null;
      return null;
    }
    if (until.difference(now) > _cooldownDuration) {
      _cooldownUntil = now.add(_cooldownDuration);
    }
    return _cooldownUntil;
  }

  void setLanguage(String lang) {
    _language = lang;
  }

  static String _modeToString(CaregiverAuthMode mode) => switch (mode) {
        CaregiverAuthMode.screenLock => 'screen_lock',
        CaregiverAuthMode.customPin => 'custom_pin',
        CaregiverAuthMode.none => 'none',
      };

  static CaregiverAuthMode _modeFromString(String? raw) => switch (raw) {
        'screen_lock' => CaregiverAuthMode.screenLock,
        'custom_pin' => CaregiverAuthMode.customPin,
        _ => CaregiverAuthMode.none,
      };

  static String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String _hashPin(String pin, String salt) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < _hashIterations; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64UrlEncode(digest);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isEnabled = prefs.getBool(prefEnabled) ?? false;
    final storedModeRaw = prefs.getString(prefAuthMode);
    _pinHash = prefs.getString(prefPinHash);
    _pinSalt = prefs.getString(prefPinSalt);
    _pinLength = prefs.getInt(prefPinLength) ?? 4;
    _legacyDefaultNotice = prefs.getBool(prefLegacyDefaultNotice) ?? false;
    _failedAttempts = prefs.getInt(prefFailedAttempts) ?? 0;
    final storedCooldownMs = prefs.getInt(prefCooldownUntilMs);
    if (storedCooldownMs != null) {
      final restored = DateTime.fromMillisecondsSinceEpoch(storedCooldownMs);
      final now = DateTime.now();
      if (now.isBefore(restored)) {
        _cooldownUntil = restored.difference(now) > _cooldownDuration
            ? now.add(_cooldownDuration)
            : restored;
      } else {
        _cooldownUntil = null;
        await prefs.remove(prefCooldownUntilMs);
      }
    } else {
      _cooldownUntil = null;
    }

    if (storedModeRaw != null) {
      _mode = _modeFromString(storedModeRaw);
      return;
    }

    // Migrate legacy v1.x / v2.0.0 installations safely without resetting protection.
    final legacyPlainPin = prefs.getString(prefFallbackPin);
    if (legacyPlainPin != null && legacyPlainPin.isNotEmpty) {
      await _saveCustomPinCredentials(prefs, legacyPlainPin,
          clearLegacyNotice: true);
      await prefs.remove(prefFallbackPin);
      _mode = CaregiverAuthMode.customPin;
      await prefs.setString(prefAuthMode, _modeToString(_mode));
      return;
    }

    if (_isEnabled) {
      final secure = await isDeviceSecure();
      if (secure) {
        _mode = CaregiverAuthMode.screenLock;
        await prefs.setString(prefAuthMode, _modeToString(_mode));
      } else {
        // Unambiguous legacy fallback state: enabled without device lock or saved PIN.
        await _saveCustomPinCredentials(prefs, defaultFallbackPin,
            clearLegacyNotice: false);
        _mode = CaregiverAuthMode.customPin;
        _legacyDefaultNotice = true;
        await prefs.setString(prefAuthMode, _modeToString(_mode));
        await prefs.setBool(prefLegacyDefaultNotice, true);
      }
      return;
    }

    _mode = CaregiverAuthMode.none;
    await prefs.setString(prefAuthMode, _modeToString(_mode));
  }

  Future<void> _saveCustomPinCredentials(
    SharedPreferences prefs,
    String pin, {
    required bool clearLegacyNotice,
  }) async {
    final salt = _generateSalt();
    final hash = _hashPin(pin, salt);
    await prefs.setString(prefPinSalt, salt);
    await prefs.setString(prefPinHash, hash);
    await prefs.setInt(prefPinLength, pin.length);
    await prefs.remove(prefFallbackPin);
    _pinSalt = salt;
    _pinHash = hash;
    _pinLength = pin.length;
    if (clearLegacyNotice) {
      _legacyDefaultNotice = false;
      await prefs.setBool(prefLegacyDefaultNotice, false);
    }
  }

  Future<void> setEnabled(bool value) async {
    _isEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefEnabled, value);
  }

  Future<void> _setMode(CaregiverAuthMode mode) async {
    _mode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefAuthMode, _modeToString(mode));
    if (mode == CaregiverAuthMode.screenLock && _legacyDefaultNotice) {
      _legacyDefaultNotice = false;
      await prefs.setBool(prefLegacyDefaultNotice, false);
    }
  }

  Future<bool> isDeviceSecure() async {
    try {
      final secure = await _channel.invokeMethod<bool>('isDeviceSecure');
      return secure ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openSecuritySettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openSecuritySettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String> getFallbackPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(prefFallbackPin) ?? '';
  }

  Future<void> setFallbackPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await _saveCustomPinCredentials(prefs, pin, clearLegacyNotice: true);
    await _setMode(CaregiverAuthMode.customPin);
  }

  bool verifyCustomPin(String pin) {
    if (_pinHash == null || _pinSalt == null) return false;
    final candidate = _hashPin(pin, _pinSalt!);
    return _constantTimeEquals(candidate, _pinHash!);
  }

  String getMethodSummary({String lang = 'en'}) {
    final s = CaregiverLockStrings(lang);
    if (!_isEnabled) {
      return switch (_mode) {
        CaregiverAuthMode.screenLock => 'Off · Screen lock saved',
        CaregiverAuthMode.customPin => 'Off · Custom PIN saved',
        CaregiverAuthMode.none => 'Off · Tap to set up',
      };
    }
    return switch (_mode) {
      CaregiverAuthMode.screenLock => 'On · ${s.useScreenLock}',
      CaregiverAuthMode.customPin =>
        _legacyDefaultNotice ? 'On · Legacy app PIN' : 'On · Custom PIN',
      CaregiverAuthMode.none => 'On · Setup required',
    };
  }

  Future<Map<String, dynamic>?> _invokeNativeAuth({
    required String title,
    required String reason,
  }) async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>(
        'authenticate',
        {'title': title, 'description': reason},
      );
    } catch (_) {
      return null;
    }
  }

  /// Unified caregiver authorization gate used by all protected actions.
  Future<bool> authenticate(
    BuildContext context, {
    String title = 'Caregiver Verification',
    String reason = 'Confirm caregiver lock to continue',
    bool autoDismissOnInactivity = false,
  }) async {
    if (!_isEnabled) return true;
    return _authorizeCurrentMode(
      context,
      title: title,
      reason: reason,
      autoDismissOnInactivity: autoDismissOnInactivity,
    );
  }

  Future<bool> _authorizeCurrentMode(
    BuildContext context, {
    required String title,
    required String reason,
    bool autoDismissOnInactivity = false,
  }) async {
    if (_mode == CaregiverAuthMode.screenLock) {
      // Official KeyguardManager.createConfirmDeviceCredentialIntent does not
      // expose a cross-API inactivity auto-cancel or outside-tap API across
      // Android 7-16; preserve native OS Cancel/Back cancellation.
      final res = await _invokeNativeAuth(title: title, reason: reason);
      if (res != null) {
        if (res['success'] == true) return true;
        if (res['reason'] == 'canceled' || res['reason'] == 'superseded') {
          return false;
        }
        if (res['reason'] == 'no_device_lock' ||
            res['reason'] == 'not_available') {
          if (!context.mounted) return false;
          return _handleMissingDeviceLockRecovery(context,
              title: title, reason: reason);
        }
      }
      return false;
    }

    if (_mode == CaregiverAuthMode.customPin && hasCustomPin) {
      if (!context.mounted) return false;
      return _promptVerifyCustomPin(
        context,
        title: title,
        autoDismissOnInactivity: autoDismissOnInactivity,
      );
    }

    // Defensive: if enabled with mode==none (corrupted prefs), guide setup cleanly.
    if (!context.mounted) return false;
    final configured = await _runFirstEnableSelection(context, enableOnSuccess: true);
    return configured;
  }

  Future<bool> _handleMissingDeviceLockRecovery(
    BuildContext context, {
    required String title,
    required String reason,
  }) async {
    final s = CaregiverLockStrings(_language);
    final action = await showDialog<CaregiverNoLockAction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaregiverNoScreenLockDialog(
        title: s.noScreenLockTitle,
        body:
            'Your phone screen lock was removed. Set up a screen lock in Android settings to unlock $title.',
        allowCustomPinFallback: false,
        onOpenSecuritySettings: openSecuritySettings,
        onCheckDeviceSecure: isDeviceSecure,
        language: _language,
      ),
    );
    if (action != CaregiverNoLockAction.openSettings || !context.mounted) {
      return false;
    }
    final res = await _invokeNativeAuth(title: title, reason: reason);
    return res?['success'] == true;
  }

  Future<void> _persistThrottleState() async {
    final prefs = await SharedPreferences.getInstance();
    if (_failedAttempts > 0) {
      await prefs.setInt(prefFailedAttempts, _failedAttempts);
    } else {
      await prefs.remove(prefFailedAttempts);
    }
    final until = activeCooldownUntil;
    if (until != null) {
      await prefs.setInt(prefCooldownUntilMs, until.millisecondsSinceEpoch);
    } else {
      await prefs.remove(prefCooldownUntilMs);
    }
  }

  Future<bool> _promptVerifyCustomPin(
    BuildContext context, {
    required String title,
    bool autoDismissOnInactivity = false,
  }) async {
    final s = CaregiverLockStrings(_language);
    var forgotTriggered = false;
    final initialCooldown = activeCooldownUntil;

    final entered = await showDialog<String>(
      context: context,
      barrierDismissible: autoDismissOnInactivity,
      builder: (_) => CaregiverPinKeypadDialog(
        title: title,
        subtitle: s.enterPinReason,
        submitLabel: s.unlock,
        pinLength: _pinLength,
        legacyNotice: _legacyDefaultNotice ? s.legacyPinNotice : null,
        initialCooldownUntil: initialCooldown,
        cooldownUntilProvider: () => activeCooldownUntil,
        autoDismissAfter:
            autoDismissOnInactivity ? const Duration(seconds: 4) : null,
        showForgotPin: true,
        language: _language,
        onForgotPin: () {
          forgotTriggered = true;
        },
        onValidatePin: (pin) async {
          final currentCooldown = activeCooldownUntil;
          if (currentCooldown != null) {
            final secs =
                (currentCooldown.difference(DateTime.now()).inMilliseconds /
                        1000)
                    .ceil()
                    .clamp(1, _cooldownDuration.inSeconds);
            return 'Too many incorrect PIN attempts. Try again in ${secs}s.';
          }
          if (verifyCustomPin(pin)) {
            _failedAttempts = 0;
            _cooldownUntil = null;
            await _persistThrottleState();
            return null;
          }
          _failedAttempts++;
          if (_failedAttempts >= _maxAttemptsBeforeCooldown) {
            _cooldownUntil = DateTime.now().add(_cooldownDuration);
            _failedAttempts = 0;
            await _persistThrottleState();
            return 'Too many incorrect PIN attempts. Try again in ${_cooldownDuration.inSeconds}s.';
          }
          await _persistThrottleState();
          return 'Incorrect PIN. Try again.';
        },
      ),
    );

    if (forgotTriggered && context.mounted) {
      await runForgotPinRecovery(context);
      return false;
    }

    return entered != null;
  }

  /// Toggles Caregiver Lock ON or OFF from the Settings switch.
  Future<bool> handleSwitchToggle(BuildContext context, bool enable) async {
    if (!enable) {
      if (!_isEnabled) return true;
      final ok = await authenticate(
        context,
        title: 'Disable Caregiver Lock',
        reason: _mode == CaregiverAuthMode.screenLock
            ? 'Confirm phone lock to disable caregiver protection'
            : 'Enter your Simple AAC caregiver PIN',
      );
      if (!ok) return false;
      await setEnabled(false);
      return true;
    }

    if (_mode == CaregiverAuthMode.none) {
      return _runFirstEnableSelection(context, enableOnSuccess: true);
    }

    // Re-enabling with saved method requires authenticating that method first.
    final ok = await _authorizeCurrentMode(
      context,
      title: 'Enable Caregiver Lock',
      reason: _mode == CaregiverAuthMode.screenLock
          ? 'Confirm phone lock to enable caregiver protection'
          : 'Enter your Simple AAC caregiver PIN',
    );
    if (!ok) return false;
    await setEnabled(true);
    return true;
  }

  Future<bool> _runFirstEnableSelection(
    BuildContext context, {
    required bool enableOnSuccess,
  }) async {
    final choice = await showDialog<CaregiverFirstEnableChoice>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaregiverFirstEnableDialog(language: _language),
    );
    if (!context.mounted ||
        choice == null ||
        choice == CaregiverFirstEnableChoice.cancel) {
      return false;
    }
    if (choice == CaregiverFirstEnableChoice.screenLock) {
      return _setupScreenLock(
        context,
        enableOnSuccess: enableOnSuccess,
        allowCustomPinFallback: true,
      );
    }
    return _setupCustomPin(context, enableOnSuccess: enableOnSuccess);
  }

  Future<bool> _setupScreenLock(
    BuildContext context, {
    required bool enableOnSuccess,
    required bool allowCustomPinFallback,
  }) async {
    final s = CaregiverLockStrings(_language);
    var secure = await isDeviceSecure();
    if (!secure && context.mounted) {
      final action = await showDialog<CaregiverNoLockAction>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CaregiverNoScreenLockDialog(
          title: s.noScreenLockTitle,
          body: s.noScreenLockBody,
          allowCustomPinFallback: allowCustomPinFallback,
          onOpenSecuritySettings: openSecuritySettings,
          onCheckDeviceSecure: isDeviceSecure,
          language: _language,
        ),
      );
      if (!context.mounted ||
          action == null ||
          action == CaregiverNoLockAction.cancel) {
        return false;
      }
      if (action == CaregiverNoLockAction.useCustomPin) {
        return _setupCustomPin(context, enableOnSuccess: enableOnSuccess);
      }
      secure = await isDeviceSecure();
      if (!secure) return false;
    }

    if (!context.mounted) return false;
    final res = await _invokeNativeAuth(
      title: 'Confirm Screen Lock',
      reason: 'Confirm your phone lock to use it for Caregiver Lock',
    );
    if (res?['success'] != true) return false;

    await _setMode(CaregiverAuthMode.screenLock);
    if (enableOnSuccess) {
      await setEnabled(true);
    }
    return true;
  }

  Future<bool> _setupCustomPin(
    BuildContext context, {
    required bool enableOnSuccess,
  }) async {
    final first = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaregiverPinKeypadDialog(
        title: 'Create Caregiver PIN',
        subtitle: 'Choose a 4-digit PIN for Simple AAC.',
        submitLabel: 'Continue',
        pinLength: 4,
        language: _language,
      ),
    );
    if (first == null || !context.mounted) return false;

    final confirmed = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaregiverPinKeypadDialog(
        title: 'Confirm Caregiver PIN',
        subtitle: 'Re-enter your 4-digit PIN to confirm.',
        submitLabel: 'Save PIN',
        pinLength: 4,
        language: _language,
        onValidatePin: (pin) async =>
            pin == first ? null : 'PINs do not match. Try again.',
      ),
    );
    if (confirmed == null) return false;

    final prefs = await SharedPreferences.getInstance();
    await _saveCustomPinCredentials(prefs, confirmed, clearLegacyNotice: true);
    await _setMode(CaregiverAuthMode.customPin);
    if (enableOnSuccess) {
      await setEnabled(true);
    }
    return true;
  }

  /// Explicit device-credential recovery flow for forgotten custom PIN.
  /// Never resets based solely on isDeviceSecure() or settings return.
  /// Returns true if PIN was reset; never auto-executes blocked actions.
  Future<bool> runForgotPinRecovery(
    BuildContext context, {
    bool fromProtectedAction = true,
  }) async {
    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaregiverForgotPinDialog(language: _language),
    );
    if (proceed != true || !context.mounted) return false;

    var secure = await isDeviceSecure();
    if (!secure && context.mounted) {
      final action = await showDialog<CaregiverNoLockAction>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CaregiverNoScreenLockDialog(
          title: 'Set up a screen lock to reset your caregiver PIN',
          body:
              'Create a PIN, pattern, or password in Android settings, then return to verify and reset your Simple AAC PIN.',
          allowCustomPinFallback: false,
          onOpenSecuritySettings: openSecuritySettings,
          onCheckDeviceSecure: isDeviceSecure,
          language: _language,
        ),
      );
      if (action != CaregiverNoLockAction.openSettings || !context.mounted) {
        return false;
      }
      secure = await isDeviceSecure();
      if (!secure) return false;
    }

    if (!context.mounted) return false;
    final res = await _invokeNativeAuth(
      title: 'Reset Caregiver PIN',
      reason: 'Confirm your device screen lock to reset your Simple AAC PIN',
    );
    if (res?['success'] != true || !context.mounted) return false;

    final saved = await _setupCustomPin(context, enableOnSuccess: false);
    if (saved && context.mounted) {
      _failedAttempts = 0;
      _cooldownUntil = null;
      await _persistThrottleState();
      if (!context.mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fromProtectedAction
                ? 'Caregiver PIN updated. Retry your action with the new PIN.'
                : 'Caregiver PIN updated.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return saved;
  }

  /// Opens the persistent Caregiver Lock Management sheet (reachable ON or OFF).
  /// Never implicitly toggles [isEnabled].
  Future<void> openManagementSheet(BuildContext context) async {
    final s = CaregiverLockStrings(_language);
    while (context.mounted) {
      final action = await showDialog<CaregiverManageAction>(
        context: context,
        builder: (_) => CaregiverManagementDialog(
          isEnabled: _isEnabled,
          currentMethodLabel: switch (_mode) {
            CaregiverAuthMode.screenLock => s.useScreenLock,
            CaregiverAuthMode.customPin =>
              _legacyDefaultNotice ? 'Legacy app PIN' : 'Custom PIN',
            CaregiverAuthMode.none => 'Not set up yet',
          },
          isScreenLockMode: _mode == CaregiverAuthMode.screenLock,
          isCustomPinMode: _mode == CaregiverAuthMode.customPin,
          legacyNotice: _legacyDefaultNotice ? s.legacyPinNotice : null,
          language: _language,
        ),
      );
      if (action == null || !context.mounted) break;

      switch (action) {
        case CaregiverManageAction.useScreenLock:
          // Authorize existing custom PIN (if protected or credential exists) before switching.
          if (_mode == CaregiverAuthMode.customPin &&
              (_isEnabled || hasCustomPin)) {
            final ok = await _promptVerifyCustomPin(
              context,
              title: s.switchToScreenLock,
            );
            if (!ok || !context.mounted) continue;
          }
          final changed = await _setupScreenLock(
            context,
            enableOnSuccess: false,
            allowCustomPinFallback: false,
          );
          if (changed && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Caregiver method set to Screen lock.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          break;

        case CaregiverManageAction.useCustomPin:
          // Authorize existing screen lock if protected or already in screen-lock mode.
          if (_mode == CaregiverAuthMode.screenLock && _isEnabled) {
            final ok = await _authorizeCurrentMode(
              context,
              title: s.switchToCustomPin,
              reason: 'Confirm screen lock before creating a custom PIN',
            );
            if (!ok || !context.mounted) continue;
          }
          final changed = await _setupCustomPin(
            context,
            enableOnSuccess: false,
          );
          if (changed && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Custom caregiver PIN saved.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          break;

        case CaregiverManageAction.changePin:
          final ok = await _promptVerifyCustomPin(
            context,
            title: 'Verify Current PIN',
          );
          if (!ok || !context.mounted) continue;
          final changed = await _setupCustomPin(
            context,
            enableOnSuccess: false,
          );
          if (changed && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Caregiver PIN changed.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          break;

        case CaregiverManageAction.forgotPin:
          await runForgotPinRecovery(context, fromProtectedAction: false);
          break;
      }
    }
  }
}
