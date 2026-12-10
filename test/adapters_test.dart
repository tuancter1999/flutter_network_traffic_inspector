import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';

const _limits = BodyCaptureLimits(maxBodyBytes: 4 * 1024, previewMaxChars: 1024);

final _bigJson = jsonEncode(List.generate(500, (i) => {'id': i, 'name': 'item $i'}));

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body);
  final String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(body, 200, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  group('DebugHttpClient', () {
    test('oversized JSON response: preview in the log, full bytes for the caller', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      final client = DebugHttpClient(
        bus: bus,
        inner: MockClient((_) async => http.Response(_bigJson, 200,
            headers: {'content-type': 'application/json'})),
      );

      final response = await client.get(Uri.parse('https://x/items'));

      expect(response.body, _bigJson); // the app is unaffected
      final body = bus.http.single.response!.body;
      expect(body.state, BodyCaptureState.preview);
      expect(body.originalSize, utf8.encode(_bigJson).length);
      expect(jsonDecode(jsonEncode(body.data)), isA<List>());
    });

    test('small request and response bodies are kept in full', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      final client = DebugHttpClient(
        bus: bus,
        inner: MockClient((_) async => http.Response('{"ok":true}', 201,
            headers: {'content-type': 'application/json'})),
      );

      await client.post(
        Uri.parse('https://x/posts'),
        headers: {'Content-Type': 'application/json'},
        body: '{"title":"foo"}',
      );

      final entry = bus.http.single;
      expect(entry.request.body.state, BodyCaptureState.full);
      expect(entry.request.body.data, '{"title":"foo"}');
      expect(entry.response!.body.data, '{"ok":true}');
    });

    test('multipart requests are described without file contents', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      final client = DebugHttpClient(
        bus: bus,
        inner: MockClient((_) async => http.Response('', 204)),
      );
      final request = http.MultipartRequest('POST', Uri.parse('https://x/upload'))
        ..fields['name'] = 'avatar'
        ..files.add(http.MultipartFile.fromBytes('file', List.filled(5000, 7),
            filename: 'a.png'));

      await client.send(request);

      final body = bus.http.single.request.body;
      expect(body.kind, BodyKind.form);
      final data = body.data! as Map;
      expect(data['fields'], {'name': 'avatar'});
      expect((data['files'] as List).single, containsPair('length', 5000));
    });
  });

  group('NetworkTrafficInterceptor (Dio)', () {
    Dio dio(NetworkDebugBus bus, _FakeAdapter adapter) => Dio()
      ..httpClientAdapter = adapter
      ..interceptors.add(NetworkTrafficInterceptor(bus: bus));

    test('oversized decoded JSON becomes a structural preview', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      final response = await dio(bus, _FakeAdapter(_bigJson)).get<dynamic>('https://x/items');

      expect((response.data as List).length, 500); // the app is unaffected
      final body = bus.http.single.response!.body;
      expect(body.state, BodyCaptureState.preview);
      expect((body.data! as List).last, endsWith('more items'));
    });

    test('FormData is described, not read', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      await dio(bus, _FakeAdapter('{}')).post<dynamic>(
        'https://x/upload',
        data: FormData.fromMap({
          'name': 'avatar',
          'file': MultipartFile.fromBytes(List.filled(5000, 7), filename: 'a.png'),
        }),
      );

      final body = bus.http.single.request.body;
      expect(body.kind, BodyKind.form);
      final files = (body.data! as Map)['files'] as List;
      expect(files.single, containsPair('filename', 'a.png'));
    });

    test('ResponseType.stream is not captured', () async {
      final bus = NetworkDebugBus(bodyLimits: _limits);
      await dio(bus, _FakeAdapter('{}')).get<ResponseBody>(
        'https://x/download',
        options: Options(responseType: ResponseType.stream),
      );

      final body = bus.http.single.response!.body;
      expect(body.state, BodyCaptureState.notCaptured);
      expect(body.kind, BodyKind.stream);
    });
  });
}
