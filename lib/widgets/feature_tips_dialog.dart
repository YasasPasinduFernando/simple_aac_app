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
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration:
          disableAnimations ? Duration.zero : const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, __) => FeatureTipsDialog(
        initialIndex: initialIndex,
        language: language,
        showStartupTips: showStartupTips,
        onShowStartupTipsChanged: onShowStartupTipsChanged,
        onShowMe: onShowMe,
      ),
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        if (disableAnimations) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<FeatureTipsDialog> createState() => _FeatureTipsDialogState();
}

class _FeatureTipsDialogState extends State<FeatureTipsDialog> {
  late int _currentIndex;
  late bool _showOnStartup;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    final total = FeatureTipsService.catalogue.length;
    _currentIndex = total == 0 ? 0 : widget.initialIndex.clamp(0, total - 1);
    _showOnStartup = widget.showStartupTips;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final availableHeight =
        (mq.size.height - mq.viewInsets.bottom).clamp(240.0, double.infinity);
    final isLandscape = mq.size.width > mq.size.height;
    final isTight = availableHeight < 500;
    final double dialogMaxWidth = isLandscape
        ? (mq.size.width * 0.82).clamp(460.0, 620.0)
        : 460.0;

    final headerTitle = switch (lang) {
      'si' => 'Feature Tips',
      'ta' => 'Feature Tips',
      _ => 'Feature Tips',
    };
    final prevLabel = switch (lang) {
      'si' => 'පෙර Tip එක',
      'ta' => 'முந்தைய Tip',
      _ => 'Previous tip',
    };
    final nextLabel = switch (lang) {
      'si' => 'ඊළඟ',
      'ta' => 'அடுத்தது',
      _ => 'Next',
    };
    final closeLabel = switch (lang) {
      'si' => 'වසන්න',
      'ta' => 'மூடு',
      _ => 'Close',
    };
    final showMeLabel = switch (lang) {
      'si' => 'පෙන්වන්න',
      'ta' => 'காட்டு',
      _ => 'Show',
    };
    final checkboxLabel = switch (lang) {
      'si' => 'App එක Open කරද්දී Tips පෙන්වන්න',
      'ta' => 'App திறக்கும்போது Tips காட்டு',
      _ => 'Show tips on startup',
    };

    final showBtn = (tip.actionType != null && widget.onShowMe != null)
        ? TextButton(
            key: const ValueKey('feature_tip_show_me_btn'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 38),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              final action = tip.actionType!;
              Navigator.of(context).pop();
              widget.onShowMe!(action);
            },
            child: Text(showMeLabel),
          )
        : null;

    final prevBtn = Semantics(
      button: true,
      label: prevLabel,
      child: Tooltip(
        message: prevLabel,
        child: OutlinedButton(
          key: const ValueKey('feature_tip_prev_btn'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: const Size(40, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _previousTip,
          child: const Icon(Icons.chevron_left_rounded, size: 20),
        ),
      ),
    );

    final nextBtn = OutlinedButton(
      key: const ValueKey('feature_tip_next_btn'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(0, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: _nextTip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(nextLabel),
          const SizedBox(width: 2),
          const Icon(Icons.chevron_right_rounded, size: 18),
        ],
      ),
    );

    final closeBtn = FilledButton(
      key: const ValueKey('feature_tip_close_btn'),
      style: FilledButton.styleFrom(
        backgroundColor: tip.accentColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        minimumSize: const Size(0, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: () => Navigator.of(context).pop(),
      child: Text(closeLabel),
    );

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 20 : 16,
        vertical: isTight ? 10 : 20,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogMaxWidth,
              maxHeight: constraints.maxHeight,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isTight ? 16 : 20,
                isTight ? 12 : 18,
                isTight ? 16 : 20,
                isTight ? 10 : 14,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StyledDialogHeader(
                    icon: Icons.lightbulb_rounded,
                    title: headerTitle,
                    subtitle: '${_currentIndex + 1} / ${tips.length}',
                    accentColor: tip.accentColor,
                  ),
                  SizedBox(height: isTight ? 8 : 12),
                  Flexible(
                    child: DialogScrollbar(
                      controller: _scrollController,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: EdgeInsets.all(isTight ? 11 : 14),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F172A)
                                    : tip.accentColor.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: tip.accentColor.withValues(
                                    alpha: isDark ? 0.35 : 0.25,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(isTight ? 6 : 8),
                                        decoration: BoxDecoration(
                                          color: tip.accentColor
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          tip.icon,
                                          color: tip.accentColor,
                                          size: isTight ? 19 : 22,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          tip.title(lang),
                                          style: TextStyle(
                                            fontSize: isTight ? 14 : 15,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white
                                                : const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: isTight ? 6 : 8),
                                  Text(
                                    tip.body(lang),
                                    style: TextStyle(
                                      fontSize: isTight ? 13 : 13.5,
                                      height: 1.4,
                                      color: isDark
                                          ? Colors.white70
                                          : const Color(0xFF334155),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: isTight ? 4 : 6),
                            CheckboxListTile(
                              key: const ValueKey(
                                  'feature_tips_startup_checkbox'),
                              value: _showOnStartup,
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              controlAffinity:
                                  ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                checkboxLabel,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              onChanged: (checked) {
                                if (checked == null) return;
                                setState(() => _showOnStartup = checked);
                                widget.onShowStartupTipsChanged(checked);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 12),
                  LayoutBuilder(
                    builder: (context, footerConstraints) {
                      final textScale = mq.textScaler.scale(1.0).clamp(1.0, 2.0);
                      final minSingleRowWidth =
                          (showBtn != null ? 316.0 : 220.0) * textScale;
                      final canFitSingleRow =
                          footerConstraints.maxWidth >= minSingleRowWidth;
                      if (canFitSingleRow) {
                        return Row(
                          children: [
                            if (showBtn != null) showBtn,
                            const Spacer(),
                            prevBtn,
                            const SizedBox(width: 6),
                            nextBtn,
                            const SizedBox(width: 8),
                            closeBtn,
                          ],
                        );
                      }
                      return Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (showBtn != null) showBtn,
                          prevBtn,
                          nextBtn,
                          closeBtn,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
