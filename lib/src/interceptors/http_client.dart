import 'package:http/http.dart' as http;
import '../network/captured_body.dart';
import '../network/network_debug_bus.dart';

/// A drop-in [http.BaseClient] wrapper that logs every request/response into
/// [NetworkDebugBus].
///
/// Wrap your existing [http.Client]:
/// ```dart
/// final client = DebugHttpClient(inner: http.Client());
/// // or simply:
/// final client = DebugHttpClient();
/// ```
///
/// The original response stream is re-buffered transparently so callers
/// receive a normal [http.StreamedResponse].
class DebugHttpClient extends http.BaseClient {
  final http.Client _inner;
  final NetworkDebugBus _bus;

  DebugHttpClient({http.Client? inner, NetworkDebugBus? bus})
      : _inner = inner ?? http.Client(),
        _bus = bus ?? networkDebugBus;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final start = DateTime.now().millisecondsSinceEpoch;

    final id = _bus.startRequest(
      NetworkRequest(
        method: request.method,
        uri: request.url,
        headers: Map<String, dynamic>.from(request.headers),
        body: _captureRequestBody(request),
      ),
    );

    try {
      final streamed = await _inner.send(request);
      final bytes = await streamed.stream.toBytes();
      final duration = DateTime.now().millisecondsSinceEpoch - start;

      _bus.completeRequest(
        id,
        response: NetworkResponse(
          statusCode: streamed.statusCode,
          // Raw bytes: only the part that is kept gets decoded.
          body: _bus.captureBody(bytes,
              contentType: _contentType(streamed.headers)),
        ),
        durationMs: duration,
      );

      return http.StreamedResponse(
        Stream.value(bytes),
        streamed.statusCode,
        contentLength: bytes.length,
        headers: streamed.headers,
        isRedirect: streamed.isRedirect,
        persistentConnection: streamed.persistentConnection,
        reasonPhrase: streamed.reasonPhrase,
        request: streamed.request,
      );
    } catch (e) {
      _bus.completeRequest(
        id,
        errorMessage: e.toString(),
        durationMs: DateTime.now().millisecondsSinceEpoch - start,
      );
      rethrow;
    }
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }

  CapturedBody _captureRequestBody(http.BaseRequest request) {
    final contentType = _contentType(request.headers);
    if (request is http.Request) {
      return _bus.captureBody(request.bodyBytes, contentType: contentType);
    }
    if (request is http.MultipartRequest) {
      return _bus.captureBody(
        {
          'fields': request.fields,
          'files': [
            for (final file in request.files)
              {
                'field': file.field,
                'filename': file.filename,
                'length': file.length,
                'contentType': file.contentType.toString(),
              },
          ],
        },
        contentType: contentType,
        kind: BodyKind.form,
      );
    }
    // StreamedRequest and custom requests: the body is a one-shot stream.
    return CapturedBody.notCaptured(BodyKind.stream, contentType: contentType);
  }

  static String? _contentType(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'content-type') return entry.value;
    }
    return null;
  }
}
