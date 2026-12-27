import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Generic HTTP request snapshot, independent of any HTTP client library.
class NetworkRequest {
  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final dynamic body;

  const NetworkRequest({
    required this.method,
    required this.uri,
    this.headers = const {},
    this.body,
  });
}

/// Generic HTTP response snapshot, independent of any HTTP client library.
class NetworkResponse {
  final int statusCode;
  final dynamic body;
  final Map<String, dynamic> headers;

  const NetworkResponse({
    required this.statusCode,
    this.body,
    this.headers = const {},
  });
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
}

/// Kind of a [WsLogEvent].
enum WsEventType { connect, send, recv, close, error, sub, unsub }

/// Represents a single WebSocket event captured by [NetworkDebugBus].
class WsLogEvent {
  final DateTime time;
  final String url;
  final WsEventType type;
  final Object? data;
  final Object? originalData;

  /// Creates an event with [time] set to the current time.
  WsLogEvent(
    this.url,
    this.type, {
    this.data,
    this.originalData,
  }) : time = DateTime.now();

  const WsLogEvent._(
    this.time,
    this.url,
    this.type, {
    this.data,
    this.originalData,
  });

  WsLogEvent copyWithData(Object? newData, {Object? originalData}) {
    return WsLogEvent._(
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
/// This is a singleton: use [NetworkDebugBus.instance].
class NetworkDebugBus extends ChangeNotifier implements ValueListenable<NetworkDebugBus> {
  NetworkDebugBus._();

  /// The only instance. The interceptors log to it and the overlay shows it.
  static final NetworkDebugBus instance = NetworkDebugBus._();

  static const int _defaultMaxLengthHttp = 80;
  static const int _defaultMaxLengthWs = 250;

  static int _maxLengthHttp = _defaultMaxLengthHttp;
  static int _maxLengthWs = _defaultMaxLengthWs;

  /// Sets how many log entries [instance] keeps.
  ///
  /// Call it once in `main()`, before `runApp()`. Calling it is optional; each
  /// omitted argument is set to its default.
  ///
  /// The oldest entries are dropped first. Use `0` to keep no entries of that
  /// kind. Throws a [RangeError] if a value is negative.
  ///
  /// If called later with a lower limit, existing entries are dropped when the
  /// next entry of that kind is added.
  static void initConfiguration({
    int maxLengthHttp = _defaultMaxLengthHttp,
    int maxLengthWs = _defaultMaxLengthWs,
  }) {
    RangeError.checkNotNegative(maxLengthHttp, 'maxLengthHttp');
    RangeError.checkNotNegative(maxLengthWs, 'maxLengthWs');
    _maxLengthHttp = maxLengthHttp;
    _maxLengthWs = maxLengthWs;
  }

  final List<NetworkTrafficEntry> _http = <NetworkTrafficEntry>[];
  final List<WsLogEvent> _ws = <WsLogEvent>[];
  int _counter = 0;

  UnmodifiableListView<NetworkTrafficEntry> get http => UnmodifiableListView(_http);
  UnmodifiableListView<WsLogEvent> get ws => UnmodifiableListView(_ws);

  /// Records the start of an HTTP request and returns a unique [id] used to
  /// correlate the response or error via [completeRequest].
  String startRequest(NetworkRequest request) {
    final id = '${_counter++}';
    _http.insert(
      0,
      NetworkTrafficEntry(id: id, time: DateTime.now(), request: request),
    );
    while (_http.length > _maxLengthHttp) {
      _http.removeLast();
    }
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
    _http[index] = NetworkTrafficEntry(
      id: old.id,
      time: old.time,
      request: old.request,
      response: response,
      errorMessage: errorMessage,
      errorBody: errorBody,
      durationMs: durationMs,
    );
    notifyListeners();
  }

  void addWs(WsLogEvent event) {
    bool shouldRecord = true;
    if (event.type == WsEventType.recv || event.type == WsEventType.send) {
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
    while (_ws.length > _maxLengthWs) {
      _ws.removeLast();
    }
    Future.microtask(notifyListeners);
  }

  void clear() {
    _http.clear();
    _ws.clear();
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) => super.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => super.removeListener(listener);

  @override
  NetworkDebugBus get value => this;
}
