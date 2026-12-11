import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../style/inspector_colors.dart';
import '../../style/inspector_text_styles.dart';

class DebugSectionTitle extends StatelessWidget {
  final String title;
  const DebugSectionTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    );
  }
}

class DebugCodeBlock extends StatefulWidget {
  final String text;
  final String filter;
  const DebugCodeBlock({super.key, required this.text, this.filter = ''});

  @override
  State<DebugCodeBlock> createState() => _DebugCodeBlockState();
}

class _DebugCodeBlockState extends State<DebugCodeBlock> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: 800),
          padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
          decoration: BoxDecoration(
            // Opaque, so the code stays readable on a light sheet too.
            color: Color.alphaBlend(InspectorColors.cardColor, InspectorColors.background),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: InspectorColors.divider),
          ),
          child: RawScrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            interactive: true,
            thumbColor: Colors.white38,
            radius: const Radius.circular(6),
            thickness: 3.5,
            padding: const EdgeInsets.only(right: 3),
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.only(right: 10),
              child: SelectableText.rich(
                TextSpan(
                  style: InspectorTextStyles.bodyCode,
                  children: _highlight(widget.text, widget.filter),
                ),
                contextMenuBuilder: (context, editableTextState) {
                  return AdaptiveTextSelectionToolbar.editableText(
                    editableTextState: editableTextState,
                  );
                },
              ),
            ),
          ),
        ),
        Positioned(
          right: 4,
          top: 4,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, color: InspectorColors.iconColor, size: 16),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.text));
            },
          ),
        ),
      ],
    );
  }

  List<TextSpan> _highlight(String source, String query) {
    if (query.isEmpty) return [TextSpan(text: source)];
    final spans = <TextSpan>[];
    final lowerSource = source.toLowerCase();
    final lowerQuery = query.toLowerCase();
    int start = 0;
    while (true) {
      final index = lowerSource.indexOf(lowerQuery, start);
      if (index < 0) {
        spans.add(TextSpan(text: source.substring(start)));
        break;
      }
      if (index > start) {
        spans.add(TextSpan(text: source.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: source.substring(index, index + query.length),
          style: const TextStyle(
            backgroundColor: InspectorColors.highlightColor,
            color: InspectorColors.highlightTextColor,
          ),
        ),
      );
      start = index + query.length;
    }
    return spans;
  }
}
