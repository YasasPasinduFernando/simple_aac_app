import 'package:flutter/material.dart';
import '../services/feature_tips_service.dart';
import 'dialog_scrollbar.dart';
import 'styled_dialog_header.dart';

class FeatureTipsDialog extends StatefulWidget {
  final int initialIndex;
  final String language;
  final bool showStartupTips;
  final ValueChanged<bool> onShowStartupTipsChanged;
  final ValueChanged<FeatureTipActionType>? onShowMe;

  const FeatureTipsDialog({
    super.key,
    required this.initialIndex,
    required this.language,
    required this.showStartupTips,
    required this.onShowStartupTipsChanged,
    this.onShowMe,
  });

  static Future<void> show(
    BuildContext context, {
    required int initialIndex,
    required String language,
    required bool showStartupTips,
    required ValueChanged<bool> onShowStartupTipsChanged,
    ValueChanged<FeatureTipActionType>? onShowMe,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => FeatureTipsDialog(
        initialIndex: initialIndex,
        language: language,
        showStartupTips: showStartupTips,
        onShowStartupTipsChanged: onShowStartupTipsChanged,
        onShowMe: onShowMe,
      ),
    );
  }

  @override
  State<FeatureTipsDialog> createState() => _FeatureTipsDialogState();
}

class _FeatureTipsDialogState extends State<FeatureTipsDialog> {
  late int _currentIndex;
  late bool _showOnStartup;

  @override
  void initState() {
    super.initState();
    final total = FeatureTipsService.catalogue.length;
    _currentIndex = total == 0 ? 0 : widget.initialIndex.clamp(0, total - 1);
    _showOnStartup = widget.showStartupTips;
  }

  void _previousTip() {
    final total = FeatureTipsService.catalogue.length;
    if (total <= 1) return;
    setState(() {
      _currentIndex = (_currentIndex - 1 + total) % total;
    });
  }

  void _nextTip() {
    final total = FeatureTipsService.catalogue.length;
    if (total <= 1) return;
    setState(() {
      _currentIndex = (_currentIndex + 1) % total;
    });
  }

  @override
  Widget build(BuildContext context) {
    const tips = FeatureTipsService.catalogue;
    final tip = tips[_currentIndex];
    final lang = widget.language;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final headerTitle = switch (lang) {
      'si' => 'ප්‍රයෝජනවත් ඉඟි',
      'ta' => 'பயனுள்ள குறிப்புகள்',
      _ => 'Feature Tips',
    };
    final prevLabel = switch (lang) {
      'si' => 'පෙර',
      'ta' => 'முந்தைய',
      _ => 'Previous',
    };
    final nextLabel = switch (lang) {
      'si' => 'ඊළඟ ඉඟිය',
      'ta' => 'அடுத்த குறிப்பு',
      _ => 'Next Tip',
    };
    final closeLabel = switch (lang) {
      'si' => 'වසන්න',
      'ta' => 'மூடு',
      _ => 'Close',
    };
    final showMeLabel = switch (lang) {
      'si' => 'පෙන්වන්න',
      'ta' => 'காட்டு',
      _ => 'Show me',
    };
    final checkboxLabel = switch (lang) {
      'si' => 'ආරම්භයේදී ඉඟි පෙන්වන්න',
      'ta' => 'தொடக்கத்தில் குறிப்புகளைக் காட்டு',
      _ => 'Show tips on startup',
    };

    return ResponsiveScrollDialog(
      maxWidth: 460,
      title: StyledDialogHeader(
        icon: Icons.lightbulb_rounded,
        title: headerTitle,
        subtitle: '${_currentIndex + 1} / ${tips.length}',
        accentColor: tip.accentColor,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0F172A)
                  : tip.accentColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: tip.accentColor.withValues(alpha: isDark ? 0.35 : 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tip.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(tip.icon, color: tip.accentColor, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tip.title(lang),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  tip.body(lang),
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            key: const ValueKey('feature_tips_startup_checkbox'),
            value: _showOnStartup,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              checkboxLabel,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
            onChanged: (checked) {
              if (checked == null) return;
              setState(() => _showOnStartup = checked);
              widget.onShowStartupTipsChanged(checked);
            },
          ),
        ],
      ),
      actions: [
        if (tip.actionType != null && widget.onShowMe != null)
          TextButton(
            key: const ValueKey('feature_tip_show_me_btn'),
            onPressed: () {
              final action = tip.actionType!;
              Navigator.of(context).pop();
              widget.onShowMe!(action);
            },
            child: Text(showMeLabel),
          ),
        TextButton(
          key: const ValueKey('feature_tip_prev_btn'),
          onPressed: _previousTip,
          child: Text(prevLabel),
        ),
        OutlinedButton(
          key: const ValueKey('feature_tip_next_btn'),
          onPressed: _nextTip,
          child: Text(nextLabel),
        ),
        FilledButton(
          key: const ValueKey('feature_tip_close_btn'),
          style: FilledButton.styleFrom(
            backgroundColor: tip.accentColor,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(closeLabel),
        ),
      ],
    );
  }
}
