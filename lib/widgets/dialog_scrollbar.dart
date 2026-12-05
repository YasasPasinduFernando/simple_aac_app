import 'package:flutter/material.dart';

/// Discoverable, draggable vertical scrollbar for overflowing dialogs.
class DialogScrollbar extends StatelessWidget {
  final ScrollController controller;
  final Widget child;

  const DialogScrollbar({
    Key? key,
    required this.controller,
    required this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return RawScrollbar(
      controller: controller,
      thumbVisibility: true,
      trackVisibility: false,
      interactive: true,
      thickness: 6.0,
      radius: const Radius.circular(6),
      crossAxisMargin: 3,
      mainAxisMargin: 6,
      thumbColor: cs.primary.withValues(alpha: isDark ? 0.80 : 0.65),
      child: child,
    );
  }
}
