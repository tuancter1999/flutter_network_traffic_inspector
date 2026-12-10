import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'captured_body.dart';

/// Generic HTTP request snapshot, independent of any HTTP client library.
class NetworkRequest {
  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;

  /// Size-bounded snapshot of the request body.
  /// Build it with [NetworkDebugBus.captureBody].
  final CapturedBody body;

  const NetworkRequest({
    required this.method,
    required this.uri,
    this.headers = const {},
    this.body = CapturedBody.none,
  });

  NetworkRequest _withBody(CapturedBody body) =>
      NetworkRequest(method: method, uri: uri, headers: headers, body: body);
}

/// Generic HTTP response snapshot, independent of any HTTP client library.
class NetworkResponse {
  final int statusCode;

  /// Size-bounded snapshot of the response body.
  /// Build it with [NetworkDebugBus.captureBody].
  final CapturedBody body;

  const NetworkResponse({
    required this.statusCode,
    this.body = CapturedBody.none,
  });

  NetworkResponse _withBody(CapturedBody body) =>
      NetworkResponse(statusCode: statusCode, body: body);
}

/// Represents a single HTTP request/response cycle captured by [NetworkDebugBus].
class NetworkTrafficEntry {
  final String id;
  final DateTime time;
  final NetworkRequest request;
  final NetworkResponse? response;

  /// Non-null when the request completed with a network/transport error.
  final String? errorMessage;

  /// Body from the error response, if any.
  final dynamic errorBody;

  final int? durationMs;

  const NetworkTrafficEntry({
    required this.id,
    required this.time,
    required this.request,
    this.response,
    this.errorMessage,
    this.errorBody,
    this.durationMs,
  });

  /// `true` when the request failed (transport error or HTTP status >= 400).
  bool get hasError =>
      errorMessage != null ||
      (response != null && response!.statusCode >= 400);

  /// Convenience accessor for the HTTP status code.
  int? get statusCode => response?.statusCode;

  int get _retainedBodySize =>
      request.body.retainedSize + (response?.body.retainedSize ?? 0);

  NetworkTrafficEntry _withEvictedBodies() => NetworkTrafficEntry(
        id: id,
        time: time,
        request: request._withBody(request.body.evicted()),
        response: response?._withBody(response!.body.evicted()),
        errorMessage: errorMessage,
        errorBody: errorBody,
        durationMs: durationMs,
      );
}

/// Represents a single WebSocket event captured by [NetworkDebugBus].
class WsLogEvent {
  final DateTime time;
  final String url;
  final String type;
  final Object? data;
  final Object? originalData;

  const WsLogEvent(
    this.time,
    this.url,
    this.type, {
    this.data,
    this.originalData,
  });

  WsLogEvent copyWithData(Object? newData, {Object? originalData}) {
    return WsLogEvent(
      time,
      url,
      type,
      data: newData,
      originalData: originalData ?? this.originalData,
    );
  }
}

/// In-memory log store for HTTP and WebSocket events.
///
/// Implements [ChangeNotifier] so widgets can rebuild reactively via
/// [AnimatedBuilder] or [ListenableBuilder].
///
/// Use the global [networkDebugBus] singleton or create a custom instance for
/// testing / isolation.
class NetworkDebugBus extends ChangeNotifier implements ValueListenable<NetworkDebugBus> {
  NetworkDebugBus({this.bodyLimits = const BodyCaptureLimits()});

  static const int _maxLengthHttp = 80;
  static const int _maxLengthWs = 250;

  /// Limits applied to captured request/response bodies.
  final BodyCaptureLimits bodyLimits;

  final List<NetworkTrafficEntry> _http = <NetworkTrafficEntry>[];
  final List<WsLogEvent> _ws = <WsLogEvent>[];
  int _counter = 0;
  int _retainedBodyBytes = 0;

  UnmodifiableListView<NetworkTrafficEntry> get http => UnmodifiableListView(_http);
  UnmodifiableListView<WsLogEvent> get ws => UnmodifiableListView(_ws);

  /// Approximate size of all HTTP bodies currently retained.
  int get retainedBodyBytes => _retainedBodyBytes;

  /// Captures [data] as a size-bounded [CapturedBody] using [bodyLimits].
  ///
  /// Accepts `String`, bytes (`List<int>`), decoded JSON (`Map`/`List`),
  /// `Stream` (not captured) or any other object (captured via `toString`).
  CapturedBody captureBody(Object? data, {String? contentType, BodyKind? kind}) =>
      BodyCapture.capture(data, contentType: contentType, kind: kind, limits: bodyLimits);

  /// Records the start of an HTTP request and returns a unique [id] used to
  /// correlate the response or error via [completeRequest].
  String startRequest(NetworkRequest request) {
    final id = '${_counter++}';
    final entry = NetworkTrafficEntry(id: id, time: DateTime.now(), request: request);
    _http.insert(0, entry);
    _retainedBodyBytes += entry._retainedBodySize;
    if (_http.length > _maxLengthHttp) {
      _retainedBodyBytes -= _http.removeLast()._retainedBodySize;
    }
    _enforceBodyBudget();
    notifyListeners();
    return id;
  }

  /// Updates the log entry identified by [id] with the final response or error.
  void completeRequest(
    String id, {
    NetworkResponse? response,
    String? errorMessage,
    dynamic errorBody,
    int? durationMs,
  }) {
    final index = _http.indexWhere((e) => e.id == id);
    if (index == -1) return;
    final old = _http[index];
    final updated = NetworkTrafficEntry(
      id: old.id,
      time: old.time,
      request: old.request,
      response: response,
      errorMessage: errorMessage,
      errorBody: errorBody,
      durationMs: durationMs,
    );
    _http[index] = updated;
    _retainedBodyBytes += updated._retainedBodySize - old._retainedBodySize;
    _enforceBodyBudget();
    notifyListeners();
  }

  /// Drops the bodies of the oldest entries (keeping their metadata) until
  /// the retained total fits in [BodyCaptureLimits.maxTotalBodyBytes].
  void _enforceBodyBudget() {
    final budget = bodyLimits.maxTotalBodyBytes;
    for (var i = _http.length - 1; i >= 0 && _retainedBodyBytes > budget; i--) {
      final entry = _http[i];
      final retained = entry._retainedBodySize;
      if (retained == 0) continue;
      _http[i] = entry._withEvictedBodies();
      _retainedBodyBytes -= retained;
    }
  }

  void addWs(WsLogEvent event) {
    bool shouldRecord = true;
    if (event.type == 'recv' || event.type == 'send') {
      final data = event.data;
      if (data is String) {
        final lower = data.toLowerCase();
        if (lower.contains('"ping"') || lower.contains('"pong"')) {
          shouldRecord = false;
        } else if (lower == 'ping' || lower == 'pong') {
          shouldRecord = false;
        }
      } else if (data is Map) {
        final action =
            (data['action'] ?? data['event'])?.toString().toLowerCase();
        if (action == 'ping' || action == 'pong') {
          shouldRecord = false;
        }
      }
    }

    if (!shouldRecord) return;

    final originalData = event.data;

    Object? displayData = event.data;
    try {
      if (event.data is String) {
        final dynamic parsed = jsonDecode(event.data as String);
        if (parsed is Map && parsed.containsKey('payload')) {
          displayData = parsed['payload'];
        }
      } else if (event.data is Map) {
        final map = event.data as Map;
        if (map.containsKey('payload')) {
          displayData = map['payload'];
        }
      }
    } catch (_) {}

    _ws.insert(0, event.copyWithData(displayData, originalData: originalData));
    if (_ws.length > _maxLengthWs) {
      _ws.removeLast();
    }
    Future.microtask(notifyListeners);
  }

  void clear() {
    _http.clear();
    _ws.clear();
    _retainedBodyBytes = 0;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) => super.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => super.removeListener(listener);

  @override
  NetworkDebugBus get value => this;
}

/// Global debug bus instance. Override in tests or pass [NetworkDebugBus] to widgets.
NetworkDebugBus networkDebugBus = NetworkDebugBus();
