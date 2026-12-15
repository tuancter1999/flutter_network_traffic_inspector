import 'dart:convert';
import 'package:dio/dio.dart' show FormData;
import 'package:flutter/material.dart';
import '../helpers/network_traffic_helper.dart';
import '../network/network_debug_bus.dart';
import '../style/inspector_colors.dart';
import '../style/inspector_text_styles.dart';
import 'widgets/curl_button.dart';
import 'widgets/detail_common.dart';
import 'widgets/inspector_detail_widgets.dart';

class NetworkTrafficEntryDetail extends StatelessWidget {
  final NetworkTrafficEntry entry;

  const NetworkTrafficEntryDetail({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: InspectorDetailSheet(
        header: _buildHeader(),
        body: Column(
          children: [
            _buildTabBar(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: TabBarView(
                  children: [
                    _buildOverview(),
                    _buildHeaders(),
                    _buildRequest(),
                    _buildResponse(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final method = entry.request.method;
    final status = entry.statusCode;
    final durationMs = entry.durationMs;
    final path = entry.request.uri.path;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              InspectorPill(method, InspectorColors.methodColor(method)),
              InspectorPill(
                status?.toString() ?? (entry.hasError ? 'ERR' : '…'),
                InspectorColors.statusColor(status, hasError: entry.hasError),
              ),
              if (durationMs != null)
                Text('$durationMs ms', style: InspectorTextStyles.caption),
            ],
          ),
          Text(
            path.isEmpty ? '/' : path,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: InspectorTextStyles.header,
          ),
          CurlButton(request: entry.request),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return const TabBar(
      // Tabs are as wide as their text, from the left edge of the content.
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: EdgeInsets.symmetric(horizontal: 4),
      labelPadding: EdgeInsets.symmetric(horizontal: 12),
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: InspectorColors.accent, width: 2),
      ),
      dividerColor: InspectorColors.divider,
      dividerHeight: 1,
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white70,
      labelStyle: InspectorTextStyles.tabActive,
      unselectedLabelStyle: InspectorTextStyles.title,
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
      tabs: [
        Tab(text: 'Overview', height: 42),
        Tab(text: 'Headers', height: 42),
        Tab(text: 'Request', height: 42),
        Tab(text: 'Response', height: 42),
      ],
    );
  }

  Widget _buildOverview() {
    final request = entry.request;
    final response = entry.response;
    final status = entry.statusCode;
    final statusText = status == null
        ? (entry.hasError ? 'ERR' : 'Pending')
        : '$status ${_reasonPhrase(status)}'.trim();
    final contentType =
        _header(response?.headers, 'content-type') ??
        _header(request.headers, 'content-type');

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        InspectorKeyValueRow(
          label: 'Request URL',
          value: request.uri.toString(),
        ),
        InspectorKeyValueRow(label: 'Method', value: request.method),
        InspectorKeyValueRow(
          label: 'Status',
          value: statusText,
          valueColor: InspectorColors.statusColor(
            status,
            hasError: entry.hasError,
          ),
        ),
        InspectorKeyValueRow(label: 'Port', value: '${request.uri.port}'),
        InspectorKeyValueRow(label: 'Content type', value: contentType ?? '--'),
        InspectorKeyValueRow(
          label: 'Request size',
          value: _sizeText(request.headers, request.body),
        ),
        InspectorKeyValueRow(
          label: 'Response size',
          value: response == null
              ? '--'
              : _sizeText(response.headers, response.body),
        ),
      ],
    );
  }

  Widget _buildHeaders() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const SizedBox(height: 8),
        const Text('Request headers', style: InspectorTextStyles.section),
        ..._headerRows(entry.request.headers),
        const SizedBox(height: 16),
        const Text('Response headers', style: InspectorTextStyles.section),
        ..._headerRows(entry.response?.headers ?? const {}),
      ],
    );
  }

  List<Widget> _headerRows(Map<String, dynamic> headers) {
    if (headers.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Text('No headers', style: InspectorTextStyles.caption),
        ),
      ];
    }
    return [
      for (final MapEntry(:key, :value) in headers.entries)
        if (key.toLowerCase() == 'authorization')
          InspectorKeyValueRow(
            label: key,
            value: _maskToken('$value'),
            valueColor: InspectorColors.prefixColor,
            icon: Icons.lock_outline,
          )
        else
          InspectorKeyValueRow(
            label: key,
            value: value is List ? value.join(', ') : '$value',
          ),
    ];
  }

  Widget _buildRequest() {
    final request = entry.request;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _bodyBlock(request.headers, request.body),
      ),
    );
  }

  Widget _buildResponse() {
    final response = entry.response;
    final error = entry.errorBody ?? entry.errorMessage;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (response != null || error == null)
            ..._bodyBlock(response?.headers ?? const {}, response?.body),
          if (error != null) ...[
            if (response != null) const SizedBox(height: 20),
            const Text('Error', style: InspectorTextStyles.section),
            const SizedBox(height: 12),
            Flexible(
              child: DebugCodeBlock(
                text: NetworkTrafficHelper.toPrettyJson(error),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _bodyBlock(Map<String, dynamic> headers, Object? body) {
    if (body == null || body == '') {
      return const [Text('No body', style: InspectorTextStyles.caption)];
    }
    final type = _header(headers, 'content-type')?.split(';').first.trim();
    final size = _sizeText(headers, body);
    return [
      Text(
        ['Body', if (type != null) type, if (size != '--') size].join(' · '),
        style: InspectorTextStyles.caption,
      ),
      const SizedBox(height: 12),
      Flexible(
        child: DebugCodeBlock(text: NetworkTrafficHelper.toPrettyJson(body)),
      ),
    ];
  }

  /// Value of the header [name], ignoring case.
  String? _header(Map<String, dynamic>? headers, String name) {
    for (final MapEntry(:key, :value) in (headers ?? const {}).entries) {
      if (key.toLowerCase() == name && value != null) {
        return value is List ? value.join(', ') : '$value';
      }
    }
    return null;
  }

  /// The `content-length` header, else the size of [body] once encoded.
  String _sizeText(Map<String, dynamic> headers, Object? body) {
    var bytes = int.tryParse(_header(headers, 'content-length') ?? '');
    try {
      bytes ??= switch (body) {
        null => 0,
        String() => utf8.encode(body).length,
        List<int>() => body.length,
        FormData() => body.length,
        _ => utf8.encode(jsonEncode(body)).length,
      };
    } catch (_) {
      return '--';
    }
    return NetworkTrafficHelper.formatSize(bytes);
  }

  /// Keeps the scheme ("Bearer") and hides the credential.
  String _maskToken(String value) {
    final space = value.indexOf(' ');
    return space < 0 ? '***' : '${value.substring(0, space)} ***';
  }

  String _reasonPhrase(int status) => switch (status) {
    200 => 'OK',
    201 => 'Created',
    202 => 'Accepted',
    204 => 'No Content',
    301 => 'Moved Permanently',
    302 => 'Found',
    304 => 'Not Modified',
    400 => 'Bad Request',
    401 => 'Unauthorized',
    403 => 'Forbidden',
    404 => 'Not Found',
    409 => 'Conflict',
    422 => 'Unprocessable Content',
    429 => 'Too Many Requests',
    500 => 'Internal Server Error',
    502 => 'Bad Gateway',
    503 => 'Service Unavailable',
    504 => 'Gateway Timeout',
    _ => '',
  };
}
