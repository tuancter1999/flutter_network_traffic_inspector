import 'dart:convert';
import 'package:flutter/material.dart';
import '../network/network_debug_bus.dart';
import '../helpers/network_traffic_helper.dart';
import '../style/inspector_colors.dart';
import '../style/inspector_text_styles.dart';
import 'widgets/detail_common.dart';
import 'widgets/inspector_detail_widgets.dart';

class WsEntryDetailSheet extends StatefulWidget {
  final WsLogEvent event;
  const WsEntryDetailSheet({super.key, required this.event});

  @override
  State<WsEntryDetailSheet> createState() => _WsEntryDetailSheetState();
}

class _WsEntryDetailSheetState extends State<WsEntryDetailSheet> {
  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final time = e.time.toLocal().toString();
    final data = e.originalData ?? e.data;

    return InspectorDetailSheet(
      header: const SizedBox(),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 5),
            const Text('Info', style: InspectorTextStyles.section),
            const SizedBox(height: 5),
            InspectorKeyValueRow(
              label: 'Type',
              value: e.type.name.toUpperCase(),
              valueColor: InspectorColors.wsEventColor(e.type),
            ),
            InspectorKeyValueRow(label: 'URL', value: e.url),
            InspectorKeyValueRow(label: 'Time', value: time),
            if (data != null) ..._buildData(data),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildData(Object data) {
    final isBinary = data is List<int>;
    final json = isBinary ? null : _encodeJson(data);
    final kind = isBinary ? 'Binary' : (json != null ? 'JSON' : 'Text');
    final text = json != null ? NetworkTrafficHelper.toPrettyJson(data) : data.toString();
    final bytes = isBinary
      ? data.length
      : utf8.encode(data is String ? data : json ?? text).length;

    return [
      const SizedBox(height: 20),
      Row(
        children: [
          const Text('Data', style: InspectorTextStyles.section),
          const SizedBox(width: 6),
          Expanded(
            child: Text('· $kind · ${_formatSize(bytes)}', style: InspectorTextStyles.caption),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Flexible(child: DebugCodeBlock(text: text)),
    ];
  }

  /// Compact JSON of [data], or null when it is not a JSON object or array.
  String? _encodeJson(Object data) {
    try {
      final value = data is String ? jsonDecode(data) : data;
      return value is Map || value is List ? jsonEncode(value) : null;
    } catch (_) {
      return null;
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
