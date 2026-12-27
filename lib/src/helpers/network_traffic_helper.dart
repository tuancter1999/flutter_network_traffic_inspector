import 'package:dio/dio.dart';
import 'dart:convert';

import '../network/network_debug_bus.dart';

abstract class NetworkTrafficHelper {
  // static Map<String, dynamic> headerToMap(Headers headers) {
  //   return headers.map.map(
  //     (k, v) => MapEntry(k, v.length == 1 ? v.first : v),
  //   );
  // }

  static String toPrettyJson(dynamic data) {
    if (data == null) return '{}';
    try {
      if (data is String) {
        final decoded = jsonDecode(data);
        return const JsonEncoder.withIndent('  ').convert(decoded);
      }
      if (data is Map || data is List) {
        return const JsonEncoder.withIndent('  ').convert(data);
      }
      return data.toString();
    } catch (_) {
      return data.toString();
    }
  }

  /// Size in B, KB or MB.
  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Builds a cURL command (POSIX shell quoting) that replays [request].
  ///
  /// Bodies that cannot be put on the command line (bytes, streams, file
  /// contents of a `FormData`) are left out, with a `#` comment above the
  /// command saying so.
  static String toCurl(NetworkRequest request) {
    final body = request.body;
    final notes = <String>[];
    final options = <String>[];

    String? contentType;
    for (final header in request.headers.entries) {
      final name = header.key.toLowerCase();
      final value = header.value;
      if (value == null || name == 'content-length') continue;
      if (name == 'content-type') {
        contentType = value.toString().toLowerCase();
        // curl -F writes its own multipart Content-Type with its own boundary.
        if (body is FormData) continue;
      }
      for (final v in value is List ? value : [value]) {
        options.add('-H ${_shellQuote('${header.key}: $v')}');
      }
    }

    var hasBody = true;
    if (body == null) {
      hasBody = false;
    } else if (body is FormData) {
      for (final field in body.fields) {
        options.add('-F ${_shellQuote('${field.key}=${field.value}')}');
      }
      for (final file in body.files) {
        final name = file.value.filename ?? 'file';
        options.add('-F ${_shellQuote('${file.key}=@$name')}');
      }
      if (body.files.isNotEmpty) {
        notes.add('Files are not captured: point each @path to a local file.');
      }
    } else if (body is String) {
      options.add('--data-raw ${_shellQuote(body)}');
    } else if (body is List<int>) {
      hasBody = false;
      notes.add('Body not included: ${body.length} bytes of binary data.');
    } else if (body is Map || body is List) {
      final isForm = contentType?.contains('x-www-form-urlencoded') ?? false;
      try {
        final encoded = isForm && body is Map<String, dynamic>
            ? Transformer.urlEncodeMap(body)
            : jsonEncode(body);
        // Dio adds the JSON Content-Type after interceptors have run.
        if (contentType == null) {
          options.insert(0, "-H 'Content-Type: application/json'");
        }
        options.add('--data-raw ${_shellQuote(encoded)}');
      } catch (_) {
        hasBody = false;
        notes.add('Body not included: it could not be encoded as JSON.');
      }
    } else {
      hasBody = false;
      notes.add('Body not included: ${body.runtimeType} is not captured.');
    }

    final method = request.method.toUpperCase();
    final String methodOption;
    if (method == 'HEAD') {
      methodOption = ' -I';
    } else if (method == 'GET' && !hasBody) {
      methodOption = '';
    } else {
      // Always explicit: with a body, curl would otherwise default to POST.
      methodOption = ' -X $method';
    }

    final command = [
      'curl$methodOption ${_shellQuote(request.uri.toString())}',
      ...options,
    ].join(' \\\n  ');
    return [for (final note in notes) '# $note', command].join('\n');
  }

  static String _shellQuote(String value) =>
      "'${value.replaceAll("'", r"'\''")}'";
}
