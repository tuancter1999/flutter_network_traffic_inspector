import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';
import 'package:network_traffic_inspector/src/helpers/network_traffic_helper.dart';

String _curl(
  String method, {
  Map<String, dynamic> headers = const {},
  Object? body,
}) =>
    NetworkTrafficHelper.toCurl(
      NetworkRequest(
        method: method,
        uri: Uri.parse('https://api.x/items?q=a b'),
        headers: headers,
        body: body,
      ),
    );

void main() {
  test('GET without body has no -X', () {
    expect(
      _curl('GET', headers: {'Accept': 'application/json'}),
      "curl 'https://api.x/items?q=a%20b' \\\n"
      "  -H 'Accept: application/json'",
    );
  });

  test('POST string body; Content-Length is dropped', () {
    expect(
      _curl(
        'post',
        headers: {'content-type': 'text/plain', 'Content-Length': '5'},
        body: 'hello',
      ),
      "curl -X POST 'https://api.x/items?q=a%20b' \\\n"
      "  -H 'content-type: text/plain' \\\n"
      "  --data-raw 'hello'",
    );
  });

  test('Map body is JSON; adds Content-Type when missing', () {
    final curl = _curl('PUT', body: {'a': 1, 'b': 'x'});
    expect(curl, contains("-X PUT"));
    expect(curl, contains("-H 'Content-Type: application/json'"));
    expect(curl, contains(r"""--data-raw '{"a":1,"b":"x"}'"""));
  });

  test('Map body with form-urlencoded Content-Type is url-encoded', () {
    final curl = _curl(
      'POST',
      headers: {'content-type': Headers.formUrlEncodedContentType},
      body: {'name': 'a b', 'n': 1},
    );
    expect(curl, contains("--data-raw 'name=a+b&n=1'"));
    expect(curl, isNot(contains('application/json')));
  });

  test('GET with a body keeps -X GET', () {
    expect(_curl('GET', body: {'a': 1}), startsWith('curl -X GET '));
  });

  test('HEAD uses -I', () {
    expect(_curl('HEAD'), startsWith("curl -I 'https://"));
  });

  test('list header values become one -H each', () {
    final curl = _curl(
      'GET',
      headers: {
        'X-Tag': ['a', 'b'],
      },
    );
    expect(curl, contains("-H 'X-Tag: a'"));
    expect(curl, contains("-H 'X-Tag: b'"));
  });

  test('FormData: -F fields and files, no multipart Content-Type header', () {
    final form = FormData.fromMap({
      'name': 'avatar',
      'file': MultipartFile.fromBytes([1, 2, 3], filename: 'a.png'),
    });
    final curl = _curl(
      'POST',
      headers: {'content-type': 'multipart/form-data; boundary=xyz'},
      body: form,
    );
    expect(curl, startsWith('# Files are not captured'));
    expect(curl, contains("-F 'name=avatar'"));
    expect(curl, contains("-F 'file=@a.png'"));
    expect(curl, isNot(contains('boundary')));
  });

  test('binary body is left out with a note', () {
    final curl = _curl('POST', body: Uint8List(10));
    expect(
      curl,
      startsWith(
        '# Body not included: 10 bytes of binary data.\ncurl -X POST',
      ),
    );
    expect(curl, isNot(contains('--data')));
  });

  test(
    'the shell reads every argument back unchanged',
    () async {
      const body = '{"msg":"it\'s \$HOME `x` \\\\ done"}\nline 2';
      final curl = _curl('POST', headers: {'X-Quote': "a'b"}, body: body);
      // Swap curl for printf so the shell prints each argument on its own line.
      final result = await Process.run(
        'sh',
        ['-c', curl.replaceFirst('curl', r"printf '%s\n'")],
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(
        result.stdout,
        [
          '-X',
          'POST',
          'https://api.x/items?q=a%20b',
          '-H',
          "X-Quote: a'b",
          '--data-raw',
          body,
          '',
        ].join('\n'),
      );
    },
    skip: Platform.isWindows,
  );
}
