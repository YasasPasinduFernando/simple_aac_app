import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum CaregiverFirstEnableChoice { screenLock, customPin, cancel }

enum CaregiverNoLockAction { openSettings, useCustomPin, cancel }

enum CaregiverManageAction {
  useScreenLock,
  useCustomPin,
  changePin,
  forgotPin,
}

class CaregiverLockStrings {
  final String lang;
  const CaregiverLockStrings(this.lang);

  String _pick(String en, String si, String ta) => switch (lang) {
        'si' => si,
        'ta' => ta,
        _ => en,
      };

  String get caregiverLock =>
      _pick('Caregiver Lock', 'රැකවරණ අගුල', 'பராமரிப்பாளர் பூட்டு');

  String get enableTitle => _pick(
      'Enable Caregiver Lock', 'රැකවරණ අගුල සක්‍රිය කරන්න', 'பராமரிப்பாளர் பூட்டை இயக்கு');

  String get enableSubtitle => _pick(
        'Choose how to prevent accidental changes to cards and settings.',
        'කාඩ්පත් සහ සැකසුම් අහම්බෙන් වෙනස් වීම වැළැක්වීමට ක්‍රමයක් තෝරන්න.',
        'அட்டைகள் மற்றும் அமைப்புகளில் தற்செயலான மாற்றங்களைத் தடுக்க ஒரு முறையைத் தேர்ந்தெடுக்கவும்.',
      );

  String get useScreenLock => _pick(
        'Use phone screen lock',
        'දුරකථන තිර අගුල භාවිතා කරන්න',
        'தொலைபேசி திரை பூட்டைப் பயன்படுத்து',
      );

  String get switchToScreenLock => _pick(
        'Switch to phone screen lock',
        'දුරකථන තිර අගුලට මාරු වන්න',
        'தொலைபேசி திரை பூட்டுக்கு மாறு',
      );

  String get recommended =>
      _pick('Recommended', 'නිර්දේශිත', 'பரிந்துரைக்கப்பட்டது');

  String get useScreenLockDesc => _pick(
        'Optional: use your phone PIN, pattern or password.',
        'විකල්ප: ඔබේ දුරකථන PIN, රටාව හෝ මුරපදය භාවිතා කරන්න.',
        'விருப்பம்: உங்கள் தொலைபேசி PIN, வடிவம் அல்லது கடவுச்சொல்லைப் பயன்படுத்தவும்.',
      );

  String get createCustomPin => _pick(
        'Create caregiver PIN',
        'රැකවරණ PIN එකක් සාදන්න',
        'பராமரிப்பாளர் PIN உருவாக்கு',
      );

  String get switchToCustomPin => _pick(
        'Switch to caregiver PIN',
        'රැකවරණ PIN වෙත මාරු වන්න',
        'பராமரிப்பாளர் PIN க்கு மாறு',
      );

  String get createCustomPinDesc => _pick(
        'Simple 4-digit app PIN. No phone lock required.',
        'සරල අංක 4ක යෙදුම් PIN එකක්. දුරකථන අගුල අවශ්‍ය නොවේ.',
        'எளிய 4-இலக்க செயலி PIN. தொலைபேசி பூட்டு தேவையில்லை.',
      );

  String get accidentalProtectionNote => _pick(
        'For accidental-change protection, not high-security access control.',
        'මෙය අහම්බෙන් වෙනස්වීම් වැළැක්වීම සඳහා මිස ඉහළ ආරක්ෂක පාලනයක් නොවේ.',
        'இது தற்செயலான மாற்றங்களைத் தடுக்க மட்டுமே, உயர்ந்த பாதுகாப்புக் கட்டுப்பாடு அல்ல.',
      );

  String get noScreenLockTitle =>
      _pick('No screen lock set', 'තිර අගුලක් සකසා නැත', 'திரை பூட்டு அமைக்கப்படவில்லை');

  String get noScreenLockBody => _pick(
        'This device does not have a secure screen lock. Set one up or choose an app PIN.',
        'මෙම උපාංගයේ ආරක්ෂිත තිර අගුලක් නොමැත. එකක් සකසන්න හෝ යෙදුම් PIN එකක් තෝරන්න.',
        'இந்தச் சாதனத்தில் பாதுகாப்பான திரை பூட்டு இல்லை. ஒன்றை அமைக்கவும் அல்லது செயலி PIN ஐத் தேர்ந்தெடுக்கவும்.',
      );

  String get setUpScreenLock =>
      _pick('Set up screen lock', 'තිර අගුල සකසන්න', 'திரை பூட்டை அமை');

  String get openAndroidSecurity => _pick(
        'Open Android security settings.',
        'Android ආරක්ෂක සැකසුම් විවෘත කරන්න.',
        'Android பாதுகாப்பு அமைப்புகளைத் திற.',
      );

  String get useAppPinInstead => _pick(
      'Use app PIN instead',
      'ඒ වෙනුවට යෙදුම් PIN භාවිතා කරන්න',
      'அதற்குப் பதிலாக செயலி PIN பயன்படுத்து');

  String get useAppPinInsteadDesc => _pick(
        'Create your own 4-digit PIN without a phone lock.',
        'දුරකථන අගුලක් නොමැතිව ඔබේම අංක 4ක PIN එකක් සාදන්න.',
        'தொலைபேசி பூட்டு இல்லாமல் 4-இலக்க PIN ஐ உருவாக்கவும்.',
      );

  String get enterPinReason => _pick(
        'Enter your Simple AAC caregiver PIN.',
        'ඔබේ Simple AAC රැකවරණ PIN කේතය ඇතුළත් කරන්න.',
        'உங்கள் Simple AAC பராமரிப்பாளர் PIN ஐ உள்ளிடவும்.',
      );

  String get legacyPinNotice => _pick(
        'Previous app default PIN was 1234 (not your phone PIN). Replace it with your own PIN or switch to screen lock.',
        'පෙර යෙදුම් පෙරනිමි PIN එක 1234 විය (ඔබේ දුරකථන PIN එක නොවේ). ඔබේම PIN එකක් හෝ තිර අගුලක් භාවිතා කරන්න.',
        'முந்தைய இயல்புநிலை செயலி PIN 1234 ஆகும் (உங்கள் தொலைபேசி PIN அல்ல). உங்கள் சொந்த PIN அல்லது திரை பூட்டிற்கு மாற்றவும்.',
      );

  String get unlock => _pick('Unlock', 'අගුළු හරින්න', 'திற');
  String get cancel => _pick('Cancel', 'අවලංගු කරන්න', 'ரத்து செய்');
  String get done => _pick('Done', 'අවසන්', 'முடிந்தது');
  String get clear => _pick('Clear', 'මකන්න', 'அழி');
  String get forgotPin => _pick('Forgot PIN?', 'PIN අමතකද?', 'PIN மறந்துவிட்டதா?');
  String get continueLabel => _pick('Continue', 'ඉදිරියට', 'தொடரவும்');

  String get manageTitle =>
      _pick('Manage Caregiver Lock', 'රැකවරණ අගුල කළමනාකරණය', 'பராமரிப்பாளர் பூட்டை நிர்வகி');

  String get manageSubtitle => _pick(
        'Choose how your board is protected. Changing the method does not change On/Off.',
        'ඔබේ පුවරුව ආරක්ෂා කරන ආකාරය තෝරන්න. ක්‍රමය වෙනස් කිරීමෙන් On/Off වෙනස් නොවේ.',
        'உங்கள் பலகை எவ்வாறு பாதுகாக்கப்படுகிறது என்பதைத் தேர்ந்தெடுக்கவும். முறையை மாற்றுவது On/Off ஐ மாற்றாது.',
      );

  String get resetPinTitle =>
      _pick('Reset caregiver PIN', 'රැකවරණ PIN යළි සකසන්න', 'பராமரிப்பாளர் PIN ஐ மீட்டமை');

  String get resetPinBody => _pick(
        'Reset your caregiver PIN using your device screen lock. Your cards and recordings will not be deleted.',
        'ඔබේ උපාංගයේ තිර අගුල භාවිතයෙන් රැකවරණ PIN යළි සකසන්න. ඔබේ කාඩ්පත් සහ හඬපට මකා නොදැමේ.',
        'உங்கள் சாதன திரை பூட்டைப் பயன்படுத்தி பராமரிப்பாளர் PIN ஐ மீட்டமைக்கவும். உங்கள் அட்டைகளும் பதிவுகளும் அழிக்கப்படாது.',
      );

  String get resetTradeoffNote => _pick(
        'If no screen lock exists, anyone able to set and authenticate a device lock can reset the app PIN.',
        'තිර අගුලක් නොමැති නම්, උපාංග අගුලක් සැකසිය හැකි ඕනෑම අයෙකුට යෙදුම් PIN යළි සැකසිය හැක.',
        'திரை பூட்டு இல்லையெனில், சாதன பூட்டை அமைத்து சரிபார்க்கக்கூடிய எவரும் செயலி PIN ஐ மீட்டமைலாம்.',
      );

  String tooManyAttempts(int secs) => _pick(
        'Too many incorrect PIN attempts. Try again in ${secs}s.',
        'වැරදි PIN වාර ගණන වැඩියි. තත්පර $secsකින් නැවත උත්සාහ කරන්න.',
        'தவறான PIN முயற்சிகள் அதிகம். $secs வினாடியில் மீண்டும் முயற்சிக்கவும்.',
      );

  String get incorrectPin => _pick(
        'Incorrect PIN. Try again.',
        'PIN එක වැරදියි. නැවත උත්සාහ කරන්න.',
        'தவறான PIN. மீண்டும் முயற்சிக்கவும்.',
      );

  String get pinsDoNotMatch => _pick(
        'PINs do not match. Try again.',
        'PIN දෙක සමාන නැහැ. නැවත උත්සාහ කරන්න.',
        'PIN-கள் பொருந்தவில்லை. மீண்டும் முயற்சிக்கவும்.',
      );

  String get createPinTitle => _pick(
        'Create Caregiver PIN',
        'Caregiver PIN එකක් හදන්න',
        'Caregiver PIN உருவாக்கவும்',
      );

  String get createPinSubtitle => _pick(
        'Choose a 4-digit PIN for Simple AAC.',
        'Simple AAC සඳහා ඉලක්කම් 4ක PIN එකක් තෝරන්න.',
        'Simple AAC-க்கு 4-இலக்க PIN-ஐத் தேர்வு செய்யவும்.',
      );

  String get confirmPinTitle => _pick(
        'Confirm Caregiver PIN',
        'Caregiver PIN තහවුරු කරන්න',
        'Caregiver PIN-ஐ உறுதிப்படுத்தவும்',
      );

  String get confirmPinSubtitle => _pick(
        'Re-enter your 4-digit PIN to confirm.',
        'තහවුරු කිරීමට ඉලක්කම් 4ක PIN එක නැවත ඇතුළත් කරන්න.',
        'உறுதிப்படுத்த 4-இலக்க PIN-ஐ மீண்டும் உள்ளிடவும்.',
      );

  String get savePin => _pick('Save PIN', 'PIN Save කරන්න', 'PIN-ஐ Save செய்');

  String get disableLockTitle => _pick(
        'Disable Caregiver Lock',
        'Caregiver Lock Off කරන්න',
        'Caregiver Lock-ஐ Off செய்',
      );

  String get disableLockReasonScreenLock => _pick(
        'Confirm phone lock to disable caregiver protection',
        'Caregiver ආරක්ෂාව Off කිරීමට Phone Lock තහවුරු කරන්න',
        'Caregiver பாதுகாப்பை Off செய்ய Phone Lock-ஐ உறுதிப்படுத்தவும்',
      );

  String get enableLockReasonScreenLock => _pick(
        'Confirm phone lock to enable caregiver protection',
        'Caregiver ආරක්ෂාව On කිරීමට Phone Lock තහවුරු කරන්න',
        'Caregiver பாதுகாப்பை On செய்ய Phone Lock-ஐ உறுதிப்படுத்தவும்',
      );

  String get confirmScreenLockTitle => _pick(
        'Confirm Screen Lock',
        'Screen Lock තහවුරු කරන්න',
        'Screen Lock-ஐ உறுதிப்படுத்தவும்',
      );

  String get confirmScreenLockReason => _pick(
        'Confirm your phone lock to use it for Caregiver Lock',
        'Caregiver Lock සඳහා භාවිතා කිරීමට Phone Lock තහවුරු කරන්න',
        'Caregiver Lock-க்குப் பயன்படுத்த Phone Lock-ஐ உறுதிப்படுத்தவும்',
      );

  String get resetPinNoLockTitle => _pick(
        'Set up a screen lock to reset your caregiver PIN',
        'Caregiver PIN Reset කිරීමට Screen Lock එකක් සකසන්න',
        'Caregiver PIN-ஐ Reset செய்ய Screen Lock அமைக்கவும்',
      );

  String get resetPinNoLockBody => _pick(
        'Create a PIN, pattern, or password in Android settings, then return to verify and reset your Simple AAC PIN.',
        'Android Settings වල PIN, Pattern හෝ Password එකක් සකසා, නැවත පැමිණ Simple AAC PIN එක Reset කරන්න.',
        'Android Settings-ல் PIN, Pattern அல்லது Password அமைத்து, திரும்பி வந்து Simple AAC PIN-ஐ Reset செய்யவும்.',
      );

  String get resetPinNativeTitle => _pick(
        'Reset Caregiver PIN',
        'Caregiver PIN Reset කරන්න',
        'Caregiver PIN-ஐ Reset செய்',
      );

  String get resetPinNativeReason => _pick(
        'Confirm your device screen lock to reset your Simple AAC PIN',
        'Simple AAC PIN Reset කිරීමට Phone Screen Lock තහවුරු කරන්න',
        'Simple AAC PIN-ஐ Reset செய்ய Phone Screen Lock-ஐ உறுதிப்படுத்தவும்',
      );

  String get customPinLabel => 'Custom PIN';

  String get legacyAppPinLabel =>
      _pick('Legacy app PIN', 'පැරණි App PIN', 'பழைய App PIN');

  String get notSetUpYetLabel =>
      _pick('Not set up yet', 'තවම සකසා නැත', 'இன்னும் அமைக்கப்படவில்லை');

  String get currentMethodLabel =>
      _pick('Current method:', 'දැනට ඇති ක්‍රමය:', 'தற்போதைய முறை:');

  String get changePinTitle => _pick(
        'Change caregiver PIN',
        'Caregiver PIN වෙනස් කරන්න',
        'Caregiver PIN-ஐ மாற்று',
      );

  String get changePinSubtitle => _pick(
        'Confirm your current PIN, then choose a new one.',
        'දැනට ඇති PIN එක තහවුරු කර, අලුත් PIN එකක් තෝරන්න.',
        'தற்போதைய PIN-ஐ உறுதிப்படுத்தி, புதிய PIN-ஐத் தேர்வு செய்யவும்.',
      );

  String get forgotOrResetPinTitle => _pick(
        'Forgot PIN? / Reset PIN',
        'PIN අමතකද? / Reset කරන්න',
        'PIN மறந்ததா? / Reset செய்',
      );

  String get forgotOrResetPinSubtitle => _pick(
        'Confirm your phone screen lock to reset your app PIN.',
        'App PIN එක Reset කිරීමට Phone Screen Lock තහවුරු කරන්න.',
        'App PIN-ஐ Reset செய்ய Phone Screen Lock-ஐ உறுதிப்படுத்தவும்.',
      );

  String get offScreenLockSaved => _pick(
        'Off · Screen lock saved',
        'Off · Screen Lock Save කර ඇත',
        'Off · Screen Lock சேமிக்கப்பட்டது',
      );

  String get offCustomPinSaved => _pick(
        'Off · Custom PIN saved',
        'Off · Custom PIN Save කර ඇත',
        'Off · Custom PIN சேமிக்கப்பட்டது',
      );

  String get offTapToSetUp => _pick(
        'Off · Tap to set up',
        'Off · සැකසීමට ඔබන්න',
        'Off · அமைக்கத் தட்டவும்',
      );

  String get onSetupRequired => _pick(
        'On · Setup required',
        'On · සැකසීම අවශ්‍යයි',
        'On · அமைப்பு தேவை',
      );

  String pinEntrySemantics(int entered, int total) => _pick(
        'PIN entry, $entered of $total digits entered',
        'PIN ඇතුළත් කිරීම, ඉලක්කම් $totalන් $enteredක් ඇතුළත් කර ඇත',
        'PIN உள்ளீடு, $total-ல் $entered இலக்கங்கள் உள்ளிடப்பட்டுள்ளன',
      );

  String get backspaceSemantics => _pick('Backspace', 'ආපසු මකන්න', 'பின்செல்');

  String digitSemantics(String digit) =>
      _pick('Digit $digit', 'අංකය $digit', 'இலக்கம் $digit');
}

class CaregiverPinKeypadDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String submitLabel;
  final int pinLength;
  final String? legacyNotice;
  final String? initialError;
  final DateTime? initialCooldownUntil;
  final DateTime? Function()? cooldownUntilProvider;
  final Duration? autoDismissAfter;
  final bool showForgotPin;
  final Future<String?> Function(String pin)? onValidatePin;
  final VoidCallback? onForgotPin;
  final String language;

  const CaregiverPinKeypadDialog({
    super.key,
    required this.title,
    required this.subtitle,
    this.submitLabel = 'Unlock',
    this.pinLength = 4,
    this.legacyNotice,
    this.initialError,
    this.initialCooldownUntil,
    this.cooldownUntilProvider,
    this.autoDismissAfter,
    this.showForgotPin = false,
    this.onValidatePin,
    this.onForgotPin,
    this.language = 'en',
  });

  @override
  State<CaregiverPinKeypadDialog> createState() =>
      _CaregiverPinKeypadDialogState();
}

class _CaregiverPinKeypadDialogState extends State<CaregiverPinKeypadDialog>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  String _entered = '';
  String? _error;
  bool _submitting = false;
  bool _isAutoDismissing = false;
  DateTime? _cooldownUntil;
  Timer? _cooldownTimer;
  Timer? _inactivityTimer;
  DateTime? _inactivityDeadline;
  late final AnimationController _shakeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final AnimationController _fadeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  late final Animation<double> _fadeAnimation =
      Tween<double>(begin: 1.0, end: 0.0).animate(
    CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
  );

  bool get _autoSubmit => widget.pinLength == 4;
  bool get _isCooldownActive =>
      _cooldownUntil != null && DateTime.now().isBefore(_cooldownUntil!);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _error = widget.initialError;
    _cooldownUntil =
        widget.initialCooldownUntil ?? widget.cooldownUntilProvider?.call();
    if (_isCooldownActive) {
      _syncCooldown(notify: false);
    }
    _resetInactivityTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (_cooldownUntil != null) {
      _syncCooldown();
    }
    if (widget.autoDismissAfter != null &&
        _inactivityDeadline != null &&
        !_submitting &&
        !_isAutoDismissing &&
        DateTime.now().isAfter(_inactivityDeadline!)) {
      _handleInactivityTimeout();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    _cooldownTimer?.cancel();
    _shakeController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _resetInactivityTimer() {
    final duration = widget.autoDismissAfter;
    _inactivityTimer?.cancel();
    if (duration == null || _isAutoDismissing) {
      _inactivityDeadline = null;
      return;
    }
    _inactivityDeadline = DateTime.now().add(duration);
    _inactivityTimer = Timer(duration, _handleInactivityTimeout);
  }

  void _cancelInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _inactivityDeadline = null;
  }

  void _handleInactivityTimeout() {
    if (!mounted || _submitting || _isAutoDismissing) return;
    _isAutoDismissing = true;
    _cancelInactivityTimer();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      Navigator.of(context).pop(null);
      return;
    }
    _fadeController.forward().whenComplete(() {
      if (mounted && !_submitting) {
        Navigator.of(context).pop(null);
      }
    });
  }

  void _syncCooldown({bool notify = true}) {
    final until = _cooldownUntil;
    if (until == null) {
      _cooldownTimer?.cancel();
      _cooldownTimer = null;
      return;
    }
    final remaining = until.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _cooldownTimer?.cancel();
      _cooldownTimer = null;
      if (notify && mounted) {
        setState(() {
          _cooldownUntil = null;
          _error = null;
        });
      } else {
        _cooldownUntil = null;
        _error = null;
      }
      return;
    }
    final secs = (remaining.inMilliseconds / 1000).ceil().clamp(1, 30);
    final msg = CaregiverLockStrings(widget.language).tooManyAttempts(secs);
    if (notify && mounted) {
      setState(() {
        _error = msg;
      });
    } else {
      _error = msg;
    }
    _cooldownTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncCooldown(),
    );
  }

  void _tapDigit(String digit) {
    if (_submitting ||
        _isCooldownActive ||
        _isAutoDismissing ||
        _entered.length >= widget.pinLength) {
      return;
    }
    HapticFeedback.selectionClick();
    final next = _entered + digit;
    final shouldAutoSubmit = _autoSubmit && next.length == widget.pinLength;
    if (shouldAutoSubmit) {
      _cancelInactivityTimer();
    } else {
      _resetInactivityTimer();
    }
    setState(() {
      _entered = next;
      _error = null;
      if (shouldAutoSubmit) {
        _submitting = true;
      }
    });
    if (shouldAutoSubmit) {
      unawaited(_submit(alreadyLocked: true));
    }
  }

  void _backspace() {
    if (_submitting ||
        _isCooldownActive ||
        _isAutoDismissing ||
        _entered.isEmpty) {
      return;
    }
    HapticFeedback.selectionClick();
    _resetInactivityTimer();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  void _clear() {
    if (_submitting ||
        _isCooldownActive ||
        _isAutoDismissing ||
        _entered.isEmpty) {
      return;
    }
    HapticFeedback.selectionClick();
    _resetInactivityTimer();
    setState(() {
      _entered = '';
      _error = null;
    });
  }

  Future<void> _submit({bool alreadyLocked = false}) async {
    if ((!alreadyLocked && _submitting) ||
        _isCooldownActive ||
        _isAutoDismissing ||
        _entered.length != widget.pinLength) {
      return;
    }
    _cancelInactivityTimer();
    final pin = _entered;
    if (!alreadyLocked) {
      setState(() {
        _submitting = true;
        _error = null;
      });
    }
    if (widget.onValidatePin == null) {
      if (mounted) {
        Navigator.of(context).pop(pin);
      }
      return;
    }
    final errorMsg = await widget.onValidatePin!(pin);
    if (!mounted) return;
    if (errorMsg == null) {
      Navigator.of(context).pop(pin);
    } else {
      HapticFeedback.heavyImpact();
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      final nextCooldown = widget.cooldownUntilProvider?.call();
      setState(() {
        _submitting = false;
        _entered = '';
        _error = errorMsg;
        if (nextCooldown != null && DateTime.now().isBefore(nextCooldown)) {
          _cooldownUntil = nextCooldown;
        }
      });
      if (_isCooldownActive) {
        _syncCooldown();
      }
      _resetInactivityTimer();
      if (!reduceMotion) {
        _shakeController.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(widget.language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final availW = mq.size.width - 32;
    final availH = mq.size.height - mq.padding.vertical - 24;
    final isLandscapeSplit = availW >= 540 && availH < 520;
    final isVeryTight = availH < 380;

    final headerBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DialogHeader(icon: Icons.lock_rounded, title: widget.title),
        SizedBox(height: isLandscapeSplit ? 8 : 10),
        Text(
          widget.subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        if (widget.legacyNotice != null) ...[
          const SizedBox(height: 8),
          _NoticeBanner(text: widget.legacyNotice!, isWarning: true),
        ],
        SizedBox(height: isLandscapeSplit ? 12 : 14),
        Semantics(
          label: s.pinEntrySemantics(_entered.length, widget.pinLength),
          excludeSemantics: true,
          child: AnimatedBuilder(
            animation: _shakeController,
            builder: (context, child) {
              final t = _shakeController.value;
              final dx = t == 0 ? 0.0 : math.sin(t * math.pi * 4) * (1 - t) * 10.0;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: widget.pinLength > 4 ? 8 : 10,
              runSpacing: 8,
              children: List.generate(widget.pinLength, (i) {
                final filled = i < _entered.length;
                final isCurrent = i == _entered.length && _error == null;
                final hasError = _error != null;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: widget.pinLength > 4 ? 36 : 44,
                  height: isVeryTight ? 42 : 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hasError
                        ? cs.error.withValues(alpha: 0.08)
                        : (isDark
                            ? cs.surfaceContainerHigh
                            : cs.surfaceContainerLowest),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hasError
                          ? cs.error
                          : (filled || isCurrent
                              ? cs.primary
                              : cs.outlineVariant.withValues(alpha: 0.8)),
                      width: (hasError || filled || isCurrent) ? 1.8 : 1.2,
                    ),
                  ),
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? (hasError ? cs.error : cs.primary)
                          : Colors.transparent,
                      border: filled
                          ? null
                          : Border.all(
                              color: hasError
                                  ? cs.error.withValues(alpha: 0.7)
                                  : cs.outline.withValues(alpha: 0.65),
                              width: 1.4,
                            ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          key: const ValueKey('caregiver_pin_error_slot'),
          constraints: const BoxConstraints(minHeight: 34),
          child: Center(
            child: _error != null
                ? Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : (_submitting && _autoSubmit
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const SizedBox.shrink()),
          ),
        ),
      ],
    );

    final actionsBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_autoSubmit) ...[
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const ValueKey('caregiver_pin_submit_btn'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: (!_submitting && _entered.length == widget.pinLength)
                  ? () => _submit()
                  : null,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      widget.submitLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        Row(
          mainAxisAlignment: widget.showForgotPin
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          children: [
            TextButton(
              key: const ValueKey('caregiver_pin_cancel_btn'),
              style: TextButton.styleFrom(minimumSize: const Size(64, 46)),
              onPressed: (_submitting || _isAutoDismissing)
                  ? null
                  : () => Navigator.of(context).pop(null),
              child: Text(s.cancel),
            ),
            if (widget.showForgotPin && widget.onForgotPin != null)
              TextButton(
                key: const ValueKey('caregiver_pin_forgot_btn'),
                style: TextButton.styleFrom(minimumSize: const Size(88, 46)),
                onPressed: (_submitting || _isAutoDismissing)
                    ? null
                    : () {
                        Navigator.of(context).pop(null);
                        widget.onForgotPin!();
                      },
                child: Text(s.forgotPin),
              ),
          ],
        ),
      ],
    );

    final keypadBlock = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: _NumericKeypad(
          clearLabel: s.clear,
          language: widget.language,
          enabled: !_submitting && !_isCooldownActive && !_isAutoDismissing,
          compact: isVeryTight,
          onDigit: _tapDigit,
          onClear: _clear,
          onBackspace: _backspace,
        ),
      ),
    );

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: isLandscapeSplit ? 10 : 18,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isLandscapeSplit ? 680 : 390,
              maxHeight: availH,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                isLandscapeSplit ? 14 : 18,
                20,
                isLandscapeSplit ? 10 : 12,
              ),
              child: isLandscapeSplit
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 11,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              headerBlock,
                              const SizedBox(height: 12),
                              actionsBlock,
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(flex: 10, child: keypadBlock),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        headerBlock,
                        const SizedBox(height: 14),
                        keypadBlock,
                        const SizedBox(height: 10),
                        actionsBlock,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  final String clearLabel;
  final String language;
  final bool enabled;
  final bool compact;
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;

  const _NumericKeypad({
    required this.clearLabel,
    required this.language,
    required this.enabled,
    this.compact = false,
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final keyHeight = compact ? 44.0 : 48.0;
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['CLEAR', '0', 'BACK'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: rows.map((row) {
        final isLastRow = row == rows.last;
        return Padding(
          padding: EdgeInsets.only(bottom: isLastRow ? 0 : 8),
          child: Row(
            children: row.map((cell) {
              final isLastCol = cell == row.last;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: isLastCol ? 0 : 8),
                  child: _buildKey(cs, isDark, keyHeight, cell),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildKey(
      ColorScheme cs, bool isDark, double keyHeight, String cell) {
    final actionFill = isDark
        ? cs.surfaceContainerHighest.withValues(alpha: 0.7)
        : cs.surfaceContainerHighest.withValues(alpha: 0.5);
    final digitFill =
        isDark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest;
    final disabledFill = cs.onSurface.withValues(alpha: isDark ? 0.08 : 0.06);
    final disabledFg = cs.onSurface.withValues(alpha: 0.34);
    final borderColor = enabled
        ? cs.outlineVariant.withValues(alpha: 0.65)
        : cs.outlineVariant.withValues(alpha: 0.25);

    if (cell == 'CLEAR') {
      return Semantics(
        button: true,
        label: clearLabel,
        child: FilledButton.tonal(
          key: const ValueKey('caregiver_key_clear'),
          style: FilledButton.styleFrom(
            minimumSize: Size(48, keyHeight),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            backgroundColor: actionFill,
            foregroundColor: cs.onSurfaceVariant,
            disabledBackgroundColor: disabledFill,
            disabledForegroundColor: disabledFg,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
              side: BorderSide(color: borderColor),
            ),
          ),
          onPressed: enabled ? onClear : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              clearLabel,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
    }
    if (cell == 'BACK') {
      return Semantics(
        button: true,
        label: CaregiverLockStrings(language).backspaceSemantics,
        child: FilledButton.tonal(
          key: const ValueKey('caregiver_key_backspace'),
          style: FilledButton.styleFrom(
            minimumSize: Size(48, keyHeight),
            backgroundColor: actionFill,
            foregroundColor: cs.onSurfaceVariant,
            disabledBackgroundColor: disabledFill,
            disabledForegroundColor: disabledFg,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
              side: BorderSide(color: borderColor),
            ),
          ),
          onPressed: enabled ? onBackspace : null,
          child: const Icon(Icons.backspace_outlined, size: 20),
        ),
      );
    }
    return Semantics(
      button: true,
      label: CaregiverLockStrings(language).digitSemantics(cell),
      child: FilledButton.tonal(
        key: ValueKey('caregiver_key_$cell'),
        style: FilledButton.styleFrom(
          minimumSize: Size(48, keyHeight),
          backgroundColor: digitFill,
          foregroundColor: cs.onSurface,
          disabledBackgroundColor: disabledFill,
          disabledForegroundColor: disabledFg,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: BorderSide(color: borderColor),
          ),
        ),
        onPressed: enabled ? () => onDigit(cell) : null,
        child: Text(
          cell,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class CaregiverFirstEnableDialog extends StatelessWidget {
  final String language;
  const CaregiverFirstEnableDialog({super.key, this.language = 'en'});

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isTight = MediaQuery.of(context).size.height < 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: isTight ? 12 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isTight ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(icon: Icons.lock_rounded, title: s.enableTitle),
                const SizedBox(height: 8),
                Text(
                  s.enableSubtitle,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                _ChoiceCard(
                  key: const ValueKey('caregiver_choice_custom_pin'),
                  icon: Icons.dialpad_rounded,
                  title: s.createCustomPin,
                  badge: s.recommended,
                  subtitle: s.createCustomPinDesc,
                  onTap: () => Navigator.of(context)
                      .pop(CaregiverFirstEnableChoice.customPin),
                ),
                const SizedBox(height: 8),
                _ChoiceCard(
                  key: const ValueKey('caregiver_choice_screen_lock'),
                  icon: Icons.screen_lock_portrait_rounded,
                  title: s.useScreenLock,
                  subtitle: s.useScreenLockDesc,
                  onTap: () => Navigator.of(context)
                      .pop(CaregiverFirstEnableChoice.screenLock),
                ),
                const SizedBox(height: 10),
                _NoticeBanner(text: s.accidentalProtectionNote),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 46)),
                  onPressed: () => Navigator.of(context)
                      .pop(CaregiverFirstEnableChoice.cancel),
                  child: Text(s.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CaregiverNoScreenLockDialog extends StatefulWidget {
  final String title;
  final String body;
  final bool allowCustomPinFallback;
  final Future<bool> Function() onOpenSecuritySettings;
  final Future<bool> Function() onCheckDeviceSecure;
  final String language;

  const CaregiverNoScreenLockDialog({
    super.key,
    required this.title,
    required this.body,
    required this.allowCustomPinFallback,
    required this.onOpenSecuritySettings,
    required this.onCheckDeviceSecure,
    this.language = 'en',
  });

  @override
  State<CaregiverNoScreenLockDialog> createState() =>
      _CaregiverNoScreenLockDialogState();
}

class _CaregiverNoScreenLockDialogState
    extends State<CaregiverNoScreenLockDialog> with WidgetsBindingObserver {
  bool _waitingForSettingsReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn) {
      _waitingForSettingsReturn = false;
      unawaited(_recheckOnReturn());
    }
  }

  Future<void> _recheckOnReturn() async {
    final secure = await widget.onCheckDeviceSecure();
    if (!mounted) return;
    if (secure) {
      Navigator.of(context).pop(CaregiverNoLockAction.openSettings);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(widget.language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isTight = MediaQuery.of(context).size.height < 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: isTight ? 12 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isTight ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(
                    icon: Icons.lock_outline_rounded, title: widget.title),
                const SizedBox(height: 8),
                Text(
                  widget.body,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                _ChoiceCard(
                  key: const ValueKey('caregiver_setup_screen_lock_btn'),
                  icon: Icons.settings_outlined,
                  title: s.setUpScreenLock,
                  subtitle: s.openAndroidSecurity,
                  onTap: () async {
                    _waitingForSettingsReturn = true;
                    final opened = await widget.onOpenSecuritySettings();
                    if (!opened && mounted) {
                      _waitingForSettingsReturn = false;
                    }
                  },
                ),
                if (widget.allowCustomPinFallback) ...[
                  const SizedBox(height: 8),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_use_app_pin_instead_btn'),
                    icon: Icons.dialpad_rounded,
                    title: s.useAppPinInstead,
                    subtitle: s.useAppPinInsteadDesc,
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverNoLockAction.useCustomPin),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 46)),
                  onPressed: () =>
                      Navigator.of(context).pop(CaregiverNoLockAction.cancel),
                  child: Text(s.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CaregiverForgotPinDialog extends StatelessWidget {
  final String language;
  const CaregiverForgotPinDialog({super.key, this.language = 'en'});

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isTight = MediaQuery.of(context).size.height < 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: isTight ? 12 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 410),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isTight ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(
                    icon: Icons.lock_reset_rounded, title: s.resetPinTitle),
                const SizedBox(height: 8),
                Text(
                  s.resetPinBody,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                _NoticeBanner(text: s.resetTradeoffNote),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('caregiver_forgot_continue_btn'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      s.continueLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 46)),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(s.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CaregiverManagementDialog extends StatelessWidget {
  final bool isEnabled;
  final String currentMethodLabel;
  final bool isScreenLockMode;
  final bool isCustomPinMode;
  final String? legacyNotice;
  final String language;

  const CaregiverManagementDialog({
    super.key,
    required this.isEnabled,
    required this.currentMethodLabel,
    required this.isScreenLockMode,
    required this.isCustomPinMode,
    this.legacyNotice,
    this.language = 'en',
  });

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final isTight = mq.size.height - mq.padding.vertical < 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: isTight ? 10 : 20,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isTight ? 500 : 430),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isTight ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(
                  icon: Icons.lock_rounded,
                  title: s.manageTitle,
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isEnabled
                          ? cs.primaryContainer
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isEnabled ? 'ON' : 'OFF',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isEnabled
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isTight ? 6 : 8),
                Text(
                  s.manageSubtitle,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                SizedBox(height: isTight ? 10 : 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? cs.surfaceContainerHigh
                        : cs.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text(
                        s.currentMethodLabel,
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          currentMethodLabel,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (legacyNotice != null) ...[
                  const SizedBox(height: 8),
                  _NoticeBanner(text: legacyNotice!, isWarning: true),
                ],
                SizedBox(height: isTight ? 8 : 10),
                _ChoiceCard(
                  key: const ValueKey('caregiver_manage_custom_pin_btn'),
                  icon: Icons.dialpad_rounded,
                  title: isCustomPinMode
                      ? s.customPinLabel
                      : (isScreenLockMode
                          ? s.switchToCustomPin
                          : s.createCustomPin),
                  badge: isCustomPinMode ? null : s.recommended,
                  subtitle: s.createCustomPinDesc,
                  selected: isCustomPinMode,
                  onTap: isCustomPinMode
                      ? null
                      : () => Navigator.of(context)
                          .pop(CaregiverManageAction.useCustomPin),
                ),
                const SizedBox(height: 6),
                _ChoiceCard(
                  key: const ValueKey('caregiver_manage_screen_lock_btn'),
                  icon: Icons.screen_lock_portrait_rounded,
                  title: isScreenLockMode
                      ? s.useScreenLock
                      : (isCustomPinMode
                          ? s.switchToScreenLock
                          : s.useScreenLock),
                  subtitle: s.useScreenLockDesc,
                  selected: isScreenLockMode,
                  onTap: isScreenLockMode
                      ? null
                      : () => Navigator.of(context)
                          .pop(CaregiverManageAction.useScreenLock),
                ),
                if (isCustomPinMode) ...[
                  const SizedBox(height: 6),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_manage_change_pin_btn'),
                    icon: Icons.edit_outlined,
                    title: s.changePinTitle,
                    subtitle: s.changePinSubtitle,
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverManageAction.changePin),
                  ),
                  const SizedBox(height: 6),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_manage_forgot_pin_btn'),
                    icon: Icons.lock_reset_rounded,
                    title: s.forgotOrResetPinTitle,
                    subtitle: s.forgotOrResetPinSubtitle,
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverManageAction.forgotPin),
                  ),
                ],
                SizedBox(height: isTight ? 10 : 14),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('caregiver_manage_done_btn'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(null),
                    child: Text(
                      s.done,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const _DialogHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: cs.primaryContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: cs.onPrimaryContainer, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final String text;
  final bool isWarning;

  const _NoticeBanner({required this.text, this.isWarning = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isWarning
            ? cs.tertiaryContainer.withValues(alpha: 0.45)
            : cs.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: isWarning
            ? Border.all(color: cs.tertiary.withValues(alpha: 0.35))
            : null,
      ),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: cs.onSurfaceVariant,
          height: 1.35,
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;

  const _ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseBg = isDark ? cs.surfaceContainerLow : cs.surfaceContainerLowest;
    return Material(
      color: selected ? cs.primaryContainer.withValues(alpha: 0.25) : baseBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color:
              selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.75),
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: selected
                        ? cs.primaryContainer
                        : cs.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: selected
                        ? cs.onPrimaryContainer
                        : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                badge!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.chevron_right_rounded,
                  size: 20,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
