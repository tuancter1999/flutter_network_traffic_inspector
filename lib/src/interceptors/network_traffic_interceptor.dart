import 'package:dio/dio.dart';
import '../network/captured_body.dart';
import '../network/network_debug_bus.dart';

/// [NetworkTrafficInterceptor] that feeds HTTP requests/responses into [NetworkDebugBus].
///
/// Add to your [Dio] instance during app initialisation:
/// ```dart
/// dio.interceptors.add(NetworkTrafficInterceptor());
/// ```
class NetworkTrafficInterceptor extends Interceptor {
  final NetworkDebugBus _bus;

  /// Creates an interceptor that logs to [bus].
  /// Defaults to the global [networkDebugBus] singleton.
  NetworkTrafficInterceptor({NetworkDebugBus? bus}) : _bus = bus ?? networkDebugBus;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final start = DateTime.now().millisecondsSinceEpoch;
    final id = _bus.startRequest(
      NetworkRequest(
        method: options.method,
        uri: options.uri,
        headers: Map<String, dynamic>.from(options.headers),
        body: _captureRequestBody(options),
      ),
    );
    options.extra['__debug_id'] = id;
    options.extra['__start'] = start;
    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final id = response.requestOptions.extra['__debug_id'] as String?;
    final start = response.requestOptions.extra['__start'] as int?;
    final duration =
    start != null ? DateTime.now().millisecondsSinceEpoch - start : null;
    if (id != null) {
      _bus.completeRequest(
        id,
        response: NetworkResponse(
          statusCode: response.statusCode ?? 0,
          body: _captureResponseBody(response),
        ),
        durationMs: duration,
      );
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final id = err.requestOptions.extra['__debug_id'] as String?;
    final start = err.requestOptions.extra['__start'] as int?;
    final duration =
    start != null ? DateTime.now().millisecondsSinceEpoch - start : null;
    if (id != null) {
      _bus.completeRequest(
        id,
        response: err.response != null
        ? NetworkResponse(
          statusCode: err.response!.statusCode ?? 0,
          body: _captureResponseBody(err.response!),
        )
        : null,
        errorMessage: err.message,
        durationMs: duration,
      );
    }
    super.onError(err, handler);
  }

  CapturedBody _captureRequestBody(RequestOptions options) {
    final data = options.data;
    final contentType = options.contentType ??
        options.headers[Headers.contentTypeHeader]?.toString();
    if (data is FormData) {
      return _bus.captureBody(_describeFormData(data),
          contentType: contentType, kind: BodyKind.form);
    }
    return _bus.captureBody(data, contentType: contentType);
  }

  CapturedBody _captureResponseBody(Response<dynamic> response) {
    final contentType = response.headers.value(Headers.contentTypeHeader);
    final data = response.data;
    if (data is ResponseBody) {
      // ResponseType.stream: the app consumes the stream; never touch it.
      return CapturedBody.notCaptured(BodyKind.stream, contentType: contentType);
    }
    return _bus.captureBody(data, contentType: contentType);
  }

  /// Describes multipart data without reading file contents.
  static Map<String, Object?> _describeFormData(FormData data) => {
        'fields': [
          for (final field in data.fields) {'name': field.key, 'value': field.value},
        ],
        'files': [
          for (final file in data.files)
            {
              'field': file.key,
              'filename': file.value.filename,
              'length': file.value.length,
              'contentType': file.value.contentType?.toString(),
            },
        ],
      };
}
