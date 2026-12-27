import 'package:flutter_test/flutter_test.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';

void main() {
  final bus = NetworkDebugBus.instance;

  // The bus and its configuration are global, so reset them between tests.
  tearDown(() {
    bus.clear();
    NetworkDebugBus.initConfiguration();
  });

  void addHttp(int count) {
    for (var i = 0; i < count; i++) {
      bus.startRequest(
        NetworkRequest(method: 'GET', uri: Uri.parse('https://a.com/$i')),
      );
    }
  }

  void addWs(int count) {
    for (var i = 0; i < count; i++) {
      bus.addWs(
        WsLogEvent('wss://a.com', WsEventType.recv, data: 'm$i'),
      );
    }
  }

  test('uses the default limits', () {
    addHttp(100);
    addWs(300);
    expect(bus.http, hasLength(80));
    expect(bus.ws, hasLength(250));
  });

  test('uses the configured limits and drops the oldest entries', () {
    NetworkDebugBus.initConfiguration(maxLengthHttp: 2, maxLengthWs: 3);
    addHttp(5);
    addWs(5);
    expect(bus.http.map((e) => e.request.uri.path), ['/4', '/3']);
    expect(bus.ws.map((e) => e.data), ['m4', 'm3', 'm2']);
  });

  test('omitted arguments return to their defaults', () {
    NetworkDebugBus.initConfiguration(maxLengthHttp: 2, maxLengthWs: 3);
    NetworkDebugBus.initConfiguration(maxLengthWs: 5);
    addHttp(100);
    addWs(10);
    expect(bus.http, hasLength(80));
    expect(bus.ws, hasLength(5));
  });

  test('a lower limit applies when the next entry is added', () {
    addHttp(10);
    addWs(10);
    NetworkDebugBus.initConfiguration(maxLengthHttp: 3, maxLengthWs: 4);
    addHttp(1);
    addWs(1);
    expect(bus.http, hasLength(3));
    expect(bus.ws, hasLength(4));
  });

  test('zero keeps no entries', () {
    NetworkDebugBus.initConfiguration(maxLengthHttp: 0, maxLengthWs: 0);
    final id = bus.startRequest(
      NetworkRequest(method: 'GET', uri: Uri.parse('https://a.com')),
    );
    bus.completeRequest(id, response: const NetworkResponse(statusCode: 200));
    addWs(1);
    expect(bus.http, isEmpty);
    expect(bus.ws, isEmpty);
  });

  test('negative limits throw and leave the configuration unchanged', () {
    expect(
      () =>
          NetworkDebugBus.initConfiguration(maxLengthHttp: 5, maxLengthWs: -1),
      throwsRangeError,
    );
    expect(
      () => NetworkDebugBus.initConfiguration(maxLengthHttp: -1),
      throwsRangeError,
    );
    addHttp(100);
    expect(bus.http, hasLength(80));
  });
}
