import 'dart:async';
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

  String get enableTitle =>
      _pick('Enable Caregiver Lock', 'රැකවරණ අගුල සක්‍රිය කරන්න', 'பராமரிப்பாளர் பூட்டை இயக்கு');

  String get enableSubtitle => _pick(
        'Choose how to prevent accidental changes to cards and settings.',
        'කාඩ්පත් සහ සැකසුම් අහම්බෙන් වෙනස් වීම වැළැක්වීමට ක්‍රමයක් තෝරන්න.',
        'அட்டைகள் மற்றும் அமைப்புகளில் தற்செயலான மாற்றங்களைத் தடுக்க ஒரு முறையைத் தேர்ந்தெடுக்கவும்.',
      );

  String get useScreenLock => _pick(
        'Use screen lock',
        'තිර අගුල භාවිතා කරන්න',
        'திரை பூட்டைப் பயன்படுத்து',
      );

  String get switchToScreenLock => _pick(
        'Switch to screen lock',
        'තිර අගුලට මාරු වන්න',
        'திரை பூட்டுக்கு மாறு',
      );

  String get recommended => _pick('Recommended', 'නිර්දේශිත', 'பரிந்துரைக்கப்பட்டது');

  String get useScreenLockDesc => _pick(
        'Use your phone PIN, pattern or password.',
        'ඔබේ දුරකථන PIN, රටාව හෝ මුරපදය භාවිතා කරන්න.',
        'உங்கள் தொலைபேசி PIN, வடிவம் அல்லது கடவுச்சொல்லைப் பயன்படுத்தவும்.',
      );

  String get createCustomPin => _pick(
        'Create custom PIN',
        'අභිරුචි PIN එකක් සාදන්න',
        'தனிப்பயன் PIN உருவாக்கு',
      );

  String get switchToCustomPin => _pick(
        'Switch to custom PIN',
        'අභිරුචි PIN වෙත මාරු වන්න',
        'தனிப்பயன் PIN க்கு மாறு',
      );

  String get createCustomPinDesc => _pick(
        'Use a separate 4-digit app PIN. No phone lock required.',
        'වෙනම අංක 4ක යෙදුම් PIN එකක් භාවිතා කරන්න. දුරකථන අගුල අවශ්‍ය නොවේ.',
        'தனி 4-இலக்க செயலி PIN பயன்படுத்தவும். தொலைபேசி பூட்டு தேவையில்லை.',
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

  String get useAppPinInstead =>
      _pick('Use app PIN instead', 'ඒ වෙනුවට යෙදුම් PIN භාවිතා කරන්න', 'அதற்குப் பதிலாக செயலி PIN பயன்படுத்து');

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
        'Choose how your communication board is protected. Changing the method does not change the On/Off setting.',
        'ඔබේ පුවරුව ආරක්ෂා කරන ආකාරය තෝරන්න. ක්‍රමය වෙනස් කිරීමෙන් On/Off සැකසුම වෙනස් නොවේ.',
        'உங்கள் பலகை எவ்வாறு பாதுகாக்கப்படுகிறது என்பதைத் தேர்ந்தெடுக்கவும். முறையை மாற்றுவது On/Off நிலையை மாற்றாது.',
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
        'திரை பூட்டு இல்லையெனில், சாதன பூட்டை அமைத்து சரிபார்க்கக்கூடிய எவரும் செயலி PIN ஐ மீட்டமைக்கலாம்.',
      );
}

class CaregiverPinKeypadDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String submitLabel;
  final int pinLength;
  final String? legacyNotice;
  final String? initialError;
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
    this.showForgotPin = false,
    this.onValidatePin,
    this.onForgotPin,
    this.language = 'en',
  });

  @override
  State<CaregiverPinKeypadDialog> createState() =>
      _CaregiverPinKeypadDialogState();
}

class _CaregiverPinKeypadDialogState extends State<CaregiverPinKeypadDialog> {
  String _entered = '';
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  void _tapDigit(String digit) {
    if (_submitting || _entered.length >= widget.pinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered += digit;
      _error = null;
    });
  }

  void _backspace() {
    if (_submitting || _entered.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  void _clear() {
    if (_submitting || _entered.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered = '';
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting || _entered.length != widget.pinLength) return;
    final pin = _entered;
    if (widget.onValidatePin == null) {
      Navigator.of(context).pop(pin);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final errorMsg = await widget.onValidatePin!(pin);
    if (!mounted) return;
    if (errorMsg == null) {
      Navigator.of(context).pop(pin);
    } else {
      setState(() {
        _submitting = false;
        _entered = '';
        _error = errorMsg;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CaregiverLockStrings(widget.language);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final mq = MediaQuery.of(context);
    final availW = mq.size.width - 32;
    final availH = mq.size.height - mq.padding.vertical - 32;
    final isLandscapeSplit = availW >= 540 && availH < 520;

    final headerBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.lock_rounded,
                color: cs.onPrimaryContainer,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        if (widget.legacyNotice != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.tertiaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.tertiary.withValues(alpha: 0.35)),
            ),
            child: Text(
              widget.legacyNotice!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Semantics(
          label:
              'PIN entry, ${_entered.length} of ${widget.pinLength} digits entered',
          excludeSemantics: true,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: List.generate(widget.pinLength, (i) {
              final filled = i < _entered.length;
              return Container(
                width: widget.pinLength > 4 ? 36 : 44,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _error != null
                        ? cs.error
                        : (filled ? cs.primary : cs.outlineVariant),
                    width: filled ? 2 : 1.3,
                  ),
                ),
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? cs.primary : Colors.transparent,
                    border: filled
                        ? null
                        : Border.all(color: cs.outline, width: 1.5),
                  ),
                ),
              );
            }),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );

    final actionsBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const ValueKey('caregiver_pin_submit_btn'),
            onPressed:
                (!_submitting && _entered.length == widget.pinLength)
                    ? _submit
                    : null,
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.submitLabel),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: widget.showForgotPin
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          children: [
            TextButton(
              key: const ValueKey('caregiver_pin_cancel_btn'),
              style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: _submitting
                  ? null
                  : () => Navigator.of(context).pop(null),
              child: Text(s.cancel),
            ),
            if (widget.showForgotPin && widget.onForgotPin != null)
              TextButton(
                key: const ValueKey('caregiver_pin_forgot_btn'),
                style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
                onPressed: _submitting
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

    final keypadBlock = _NumericKeypad(
      clearLabel: s.clear,
      enabled: !_submitting,
      onDigit: _tapDigit,
      onClear: _clear,
      onBackspace: _backspace,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isLandscapeSplit ? 700 : 400,
            maxHeight: availH,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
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
                            const SizedBox(height: 14),
                            actionsBlock,
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(flex: 10, child: keypadBlock),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerBlock,
                      const SizedBox(height: 16),
                      keypadBlock,
                      const SizedBox(height: 14),
                      actionsBlock,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  final String clearLabel;
  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;

  const _NumericKeypad({
    required this.clearLabel,
    required this.enabled,
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['CLEAR', '0', 'BACK'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: row.map((cell) {
              final isLast = cell == row.last;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: isLast ? 0 : 8),
                  child: _buildKey(context, cs, cell),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildKey(BuildContext context, ColorScheme cs, String cell) {
    if (cell == 'CLEAR') {
      return Semantics(
        button: true,
        label: clearLabel,
        child: OutlinedButton(
          key: const ValueKey('caregiver_key_clear'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 50),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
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
        label: 'Backspace',
        child: OutlinedButton(
          key: const ValueKey('caregiver_key_backspace'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: enabled ? onBackspace : null,
          child: const Icon(Icons.backspace_outlined, size: 20),
        ),
      );
    }
    return Semantics(
      button: true,
      label: 'Digit $cell',
      child: FilledButton.tonal(
        key: ValueKey('caregiver_key_$cell'),
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          backgroundColor: cs.surfaceContainerHighest.withValues(alpha: 0.6),
          foregroundColor: cs.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: enabled ? () => onDigit(cell) : null,
        child: Text(
          cell,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(icon: Icons.lock_rounded, title: s.enableTitle),
                const SizedBox(height: 10),
                Text(
                  s.enableSubtitle,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                _ChoiceCard(
                  key: const ValueKey('caregiver_choice_screen_lock'),
                  title: s.useScreenLock,
                  badge: s.recommended,
                  subtitle: s.useScreenLockDesc,
                  onTap: () => Navigator.of(context)
                      .pop(CaregiverFirstEnableChoice.screenLock),
                ),
                const SizedBox(height: 10),
                _ChoiceCard(
                  key: const ValueKey('caregiver_choice_custom_pin'),
                  title: s.createCustomPin,
                  subtitle: s.createCustomPinDesc,
                  onTap: () => Navigator.of(context)
                      .pop(CaregiverFirstEnableChoice.customPin),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    s.accidentalProtectionNote,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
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
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(icon: Icons.lock_outline_rounded, title: widget.title),
                const SizedBox(height: 10),
                Text(
                  widget.body,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                _ChoiceCard(
                  key: const ValueKey('caregiver_setup_screen_lock_btn'),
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
                  const SizedBox(height: 10),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_use_app_pin_instead_btn'),
                    title: s.useAppPinInstead,
                    subtitle: s.useAppPinInsteadDesc,
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverNoLockAction.useCustomPin),
                  ),
                ],
                const SizedBox(height: 10),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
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
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(
                    icon: Icons.lock_reset_rounded, title: s.resetPinTitle),
                const SizedBox(height: 10),
                Text(
                  s.resetPinBody,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    s.resetTradeoffNote,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('caregiver_forgot_continue_btn'),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(s.continueLabel),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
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
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DialogHeader(icon: Icons.lock_rounded, title: s.manageTitle),
                const SizedBox(height: 10),
                Text(
                  s.manageSubtitle,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current method',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              currentMethodLabel,
                              style: TextStyle(
                                  fontSize: 13, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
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
                    ],
                  ),
                ),
                if (legacyNotice != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.tertiaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      legacyNotice!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _ChoiceCard(
                  key: const ValueKey('caregiver_manage_screen_lock_btn'),
                  title: isScreenLockMode
                      ? '${s.useScreenLock} · selected'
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
                const SizedBox(height: 8),
                _ChoiceCard(
                  key: const ValueKey('caregiver_manage_custom_pin_btn'),
                  title: isCustomPinMode
                      ? 'Use custom PIN · selected'
                      : (isScreenLockMode
                          ? s.switchToCustomPin
                          : s.createCustomPin),
                  subtitle: s.createCustomPinDesc,
                  selected: isCustomPinMode,
                  onTap: isCustomPinMode
                      ? null
                      : () => Navigator.of(context)
                          .pop(CaregiverManageAction.useCustomPin),
                ),
                if (isCustomPinMode) ...[
                  const SizedBox(height: 8),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_manage_change_pin_btn'),
                    title: 'Change caregiver PIN',
                    subtitle: 'Confirm your current PIN, then choose a new one.',
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverManageAction.changePin),
                  ),
                  const SizedBox(height: 8),
                  _ChoiceCard(
                    key: const ValueKey('caregiver_manage_forgot_pin_btn'),
                    title: 'Forgot PIN? / Reset PIN',
                    subtitle:
                        'Confirm your phone screen lock to reset your app PIN.',
                    onTap: () => Navigator.of(context)
                        .pop(CaregiverManageAction.forgotPin),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('caregiver_manage_done_btn'),
                    onPressed: () => Navigator.of(context).pop(null),
                    child: Text(s.done),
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
  const _DialogHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: cs.onPrimaryContainer, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;

  const _ChoiceCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.badge,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? cs.primaryContainer.withValues(alpha: 0.25)
          : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
