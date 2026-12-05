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

/// Responsive dialog shell with a visible, draggable vertical scrollbar and
/// automatic landscape / keyboard inset adaptation.
class ResponsiveScrollDialog extends StatefulWidget {
  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final double maxWidth;
  final double borderRadius;

  const ResponsiveScrollDialog({
    Key? key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.maxWidth = 440,
    this.borderRadius = 24,
  }) : super(key: key);

  @override
  State<ResponsiveScrollDialog> createState() => _ResponsiveScrollDialogState();
}

class _ResponsiveScrollDialogState extends State<ResponsiveScrollDialog> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final isTight =
        mq.size.height > 0 && (mq.size.height - mq.viewInsets.bottom < 480);

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: isTight ? 8 : 20,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.maxWidth,
              maxHeight: constraints.maxHeight,
            ),
            child: DialogScrollbar(
              controller: _controller,
              child: SingleChildScrollView(
                controller: _controller,
                padding: EdgeInsets.fromLTRB(
                  20,
                  isTight ? 14 : 20,
                  20,
                  isTight ? 12 : 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    widget.title,
                    SizedBox(height: isTight ? 10 : 14),
                    widget.content,
                    if (widget.actions.isNotEmpty) ...[
                      SizedBox(height: isTight ? 10 : 14),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: widget.actions,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
