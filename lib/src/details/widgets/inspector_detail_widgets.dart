import 'package:flutter/material.dart';

import '../../style/inspector_colors.dart';
import '../../style/inspector_text_styles.dart';

/// Frame of a detail bottom sheet: drag handle, then [header] beside the close
/// button, then [body] in the remaining height. [body] handles its own scrolling
/// and padding.
class InspectorDetailSheet extends StatelessWidget {
  final Widget header;
  final Widget body;
  const InspectorDetailSheet({
    super.key,
    required this.header,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: InspectorColors.border,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: header),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.close,
                  color: InspectorColors.unselectColor,
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 36, height: 36),
                style: const ButtonStyle(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: body),
        SizedBox(
          height: MediaQuery.of(context).padding.bottom + 5.0,
        ), //BottomSafe
      ],
    );
  }
}

/// A key column and a selectable value, separated from the next row by a line.
class InspectorKeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  /// Shown before the value, in [valueColor].
  final IconData? icon;

  const InspectorKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: InspectorColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: InspectorTextStyles.label),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                if (icon != null) Icon(icon, size: 14, color: valueColor),
                Expanded(
                  child: SelectableText(
                    value,
                    style:
                        InspectorTextStyles.body2.copyWith(color: valueColor),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A tinted label with an outline, for methods, statuses and event types.
class InspectorPill extends StatelessWidget {
  final String text;
  final Color color;
  final TextStyle style;
  final double horizontalPadding;

  const InspectorPill(
    this.text,
    this.color, {
    this.style = InspectorTextStyles.caption,
    this.horizontalPadding = 8,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: color.a * 0.2),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: style.copyWith(color: color)),
    );
  }
}
