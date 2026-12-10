import 'package:flutter_test/flutter_test.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';

void main() {
  // Each 'x' * 3000 body retains ~3000 bytes; the budget fits about three.
  NetworkDebugBus newBus() => NetworkDebugBus(
        bodyLimits: const BodyCaptureLimits(
          maxBodyBytes: 4000,
          maxTotalBodyBytes: 10000,
        ),
      );

  String start(NetworkDebugBus bus, int i) => bus.startRequest(
        NetworkRequest(
          method: 'POST',
          uri: Uri.parse('https://x/$i'),
          body: bus.captureBody('x' * 3000),
        ),
      );

  test('oldest bodies are evicted first; metadata is kept', () {
    final bus = newBus();
    for (var i = 0; i < 5; i++) {
      start(bus, i);
    }

    expect(bus.retainedBodyBytes, lessThanOrEqualTo(10000));
    expect(bus.http, hasLength(5)); // no entry is lost

    final byUrl = {for (final e in bus.http) e.request.uri.path: e.request.body};
    expect(byUrl['/0']!.state, BodyCaptureState.evicted);
    expect(byUrl['/1']!.state, BodyCaptureState.evicted);
    for (final path in ['/2', '/3', '/4']) {
      expect(byUrl[path]!.state, BodyCaptureState.full, reason: path);
    }
    expect(byUrl['/0']!.originalSize, 3000);
  });

  test('completing a request accounts for the response body', () {
    final bus = newBus();
    final id = start(bus, 0);
    expect(bus.retainedBodyBytes, 3000);

    bus.completeRequest(
      id,
      response: NetworkResponse(statusCode: 200, body: bus.captureBody('y' * 2000)),
    );
    expect(bus.retainedBodyBytes, 5000);

    // Completing again (e.g. retried response) replaces, not adds.
    bus.completeRequest(
      id,
      response: NetworkResponse(statusCode: 200, body: bus.captureBody('y' * 1000)),
    );
    expect(bus.retainedBodyBytes, 4000);
  });

  test('entries dropped by the 80-entry cap release their bodies', () {
    final bus = NetworkDebugBus();
    for (var i = 0; i < 100; i++) {
      bus.startRequest(NetworkRequest(
        method: 'GET',
        uri: Uri.parse('https://x/$i'),
        body: bus.captureBody('z' * 100),
      ));
    }
    expect(bus.http, hasLength(80));
    expect(bus.retainedBodyBytes, 80 * 100);
  });

  test('clear() resets the retained size', () {
    final bus = newBus();
    start(bus, 0);
    bus.clear();
    expect(bus.retainedBodyBytes, 0);
  });
}
