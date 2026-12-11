import 'package:flutter/material.dart';

import '../../style/inspector_colors.dart';
import '../../style/inspector_text_styles.dart';

/// Frame of a detail bottom sheet: drag handle, then [header] beside the close
/// button, then [body] in the remaining height. [body] handles its own scrolling
/// and padding.
class InspectorDetailSheet extends StatelessWidget {
  final Widget header;
  final Widget body;
  const InspectorDetailSheet({super.key, required this.header, required this.body});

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
            children: [
              Expanded(child: header),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: InspectorColors.unselectColor, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              ),
            ],
          ),
        ),
        Expanded(child: body),
        SizedBox(height: MediaQuery.of(context).padding.bottom + 5.0), //BottomSafe
      ],
    );
  }
}

/// A key column and a selectable value, separated from the next row by a line.
class InspectorKeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const InspectorKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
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
          SizedBox(width: 112, child: Text(label, style: InspectorTextStyles.label)),
          Expanded(
            child: SelectableText(
              value,
              style: InspectorTextStyles.body2.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}
