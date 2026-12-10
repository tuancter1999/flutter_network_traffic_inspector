import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'widgets/detail_common.dart';
import '../network/captured_body.dart';
import '../network/network_debug_bus.dart';
import '../helpers/network_traffic_helper.dart';

class NetworkTrafficEntryDetail extends StatefulWidget {
  final NetworkTrafficEntry entry;

  const NetworkTrafficEntryDetail({super.key, required this.entry});

  @override
  State<NetworkTrafficEntryDetail> createState() => _NetworkTrafficEntryDetailState();
}

class _NetworkTrafficEntryDetailState extends State<NetworkTrafficEntryDetail> {
  // Formatted once when the sheet opens — never in build().
  late final String _infoText;
  late final String _requestHeadersText;
  late final _BodyView _requestBody;
  late final _BodyView _responseBody;
  late final String? _errorText;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    final formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
    final endTime = entry.durationMs != null
        ? entry.time.add(Duration(milliseconds: entry.durationMs!))
        : null;
    _infoText = NetworkTrafficHelper.toPrettyJson({
      'Method': entry.request.method,
      'Status Code': entry.statusCode?.toString() ?? '--',
      'Duration (ms)': entry.durationMs?.toString() ?? '--',
      'URL': entry.request.uri.toString(),
      'Start Time': formatter.format(entry.time.toLocal()),
      if (endTime != null) 'End Time': formatter.format(endTime.toLocal()),
    });
    _requestHeadersText = NetworkTrafficHelper.toPrettyJson(entry.request.headers);
    _requestBody = _BodyView.of(entry.request.body);
    _responseBody = _BodyView.of(entry.response?.body ?? CapturedBody.none);
    final errorData = entry.errorBody ?? entry.errorMessage;
    _errorText = errorData == null ? null : NetworkTrafficHelper.toPrettyJson(errorData);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: _buildBody(),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const SizedBox(width: 18),
          const Text(
            'HTTP Details',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.black, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        const DebugSectionTitle('Info'),
        DebugCodeBlock(text: _infoText, filter: ''),
        const SizedBox(height: 12),
        const DebugSectionTitle('Request Header'),
        DebugCodeBlock(text: _requestHeadersText, filter: ''),
        const SizedBox(height: 12),
        const DebugSectionTitle('Request Body'),
        ..._requestBody.build(),
        const SizedBox(height: 12),
        const DebugSectionTitle('Response'),
        ..._responseBody.build(),
        if (_errorText != null) ...[
          const SizedBox(height: 12),
          const DebugSectionTitle('Error'),
          DebugCodeBlock(text: _errorText, filter: ''),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Display text + explanatory note for a [CapturedBody], computed once.
class _BodyView {
  const _BodyView(this.text, this.note);

  final String? text;
  final String? note;

  factory _BodyView.of(CapturedBody body) {
    final size = _describeSize(body);
    final type = body.contentType != null ? ', ${body.contentType}' : '';
    switch (body.state) {
      case BodyCaptureState.full:
        if (body.isEmpty) return const _BodyView(null, 'No body');
        final data = body.data;
        final text = body.kind == BodyKind.json || data is Map || data is List
            ? NetworkTrafficHelper.toPrettyJson(data)
            : '$data';
        return _BodyView(text, null);
      case BodyCaptureState.preview:
        return _BodyView(
          NetworkTrafficHelper.toPrettyJson(body.data),
          'Preview only — the body${body.originalSize != null ? ' ($size)' : ''} '
          'exceeds the capture limit. '
          'Values starting with “…” mark content that was left out, so this is '
          'valid JSON but not the full response.',
        );
      case BodyCaptureState.truncatedText:
        return _BodyView(
          '${body.data}',
          'Showing the first ${_formatBytes((body.data as String).length)} of $size — '
          'the text is cut off.',
        );
      case BodyCaptureState.notCaptured:
        return _BodyView(
          null,
          body.kind == BodyKind.binary
              ? 'Binary content ($size$type) is not captured.'
              : 'Streamed body$type is not captured.',
        );
      case BodyCaptureState.evicted:
        return _BodyView(
          null,
          'Body ($size) was dropped to keep the inspector within its memory budget.',
        );
    }
  }

  List<Widget> build() => [
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              note!,
              style: const TextStyle(color: Colors.black54, fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ),
        if (text != null) DebugCodeBlock(text: text!, filter: ''),
      ];

  static String _describeSize(CapturedBody body) {
    final size = body.originalSize;
    if (size == null) return 'unknown size';
    return '${body.sizeIsEstimate ? '≈ ' : ''}${_formatBytes(size)}';
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
