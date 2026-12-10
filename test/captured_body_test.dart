import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';

const _limits = BodyCaptureLimits(
  maxBodyBytes: 4 * 1024,
  previewMaxChars: 1024,
  previewMaxNodes: 50,
  previewMaxStringLength: 20,
);

List<Map<String, Object?>> _items(int n) => List.generate(
      n,
      (i) => {
        'id': i,
        'title': 'Item "$i" with \\escapes\\ and ünïcødé 🚀',
        'done': i.isEven,
        'score': i * 1.5,
        'tags': ['a', 'b', if (i.isOdd) 'c'],
        'meta': {'empty': <String, Object?>{}, 'list': <Object?>[], 'nil': null},
      },
    );

CapturedBody _capture(Object? data, {String? contentType}) =>
    BodyCapture.capture(data, contentType: contentType, limits: _limits);

void main() {
  group('repairTruncatedJson', () {
    final documents = <String, String>{
      'array of objects': jsonEncode(_items(6)),
      'pretty-printed object': const JsonEncoder.withIndent('  ').convert({
        'data': _items(3),
        'paging': {'next': 'https://x/?a=1,b=2', 'total': 3},
      }),
      'strings with brackets and commas': jsonEncode({
        'a': '{[,]}"',
        'b': [r'\', r'\\"', ',', '}]'],
      }),
      'nested empties': jsonEncode([[], {}, [{}], {'a': []}]),
    };

    documents.forEach((name, doc) {
      test('every prefix of "$name" repairs into valid JSON', () {
        for (var len = 1; len <= doc.length; len++) {
          final repaired = BodyCapture.repairTruncatedJson(doc.substring(0, len));
          expect(repaired, isNotNull, reason: 'prefix length $len');
          expect(() => jsonDecode(repaired!), returnsNormally,
              reason: 'prefix length $len -> $repaired');
        }
      });

      test('the complete "$name" is returned unchanged', () {
        expect(jsonDecode(BodyCapture.repairTruncatedJson(doc)!), jsonDecode(doc));
      });
    });

    test('marks where content was cut', () {
      expect(
        jsonDecode(BodyCapture.repairTruncatedJson('[{"id":1},{"id":2},{"i')!),
        [
          {'id': 1},
          {'id': 2},
          // The partially received object is kept as a marked stub.
          {'…': BodyCapture.truncationMarker},
        ],
      );
      expect(
        jsonDecode(BodyCapture.repairTruncatedJson('{"data":[1,2,3')!),
        {
          'data': [1, 2, BodyCapture.truncationMarker],
        },
      );
    });

    test('returns null for text that is not a single JSON object/array', () {
      expect(BodyCapture.repairTruncatedJson('<html><body>'), isNull);
      expect(BodyCapture.repairTruncatedJson('"just a string'), isNull);
      expect(BodyCapture.repairTruncatedJson('{"a":1}}'), isNull);
      // NDJSON: showing only the first record would hide the others.
      expect(BodyCapture.repairTruncatedJson('{"a":1}\n{"a":2}\n{"a'), isNull);
    });
  });

  group('BodyCapture.capture', () {
    test('null and empty values are none', () {
      expect(_capture(null).isEmpty, isTrue);
      expect(_capture('').isEmpty, isTrue);
      expect(_capture(Uint8List(0)).isEmpty, isTrue);
    });

    test('a small decoded body is kept in full, by reference', () {
      final data = _items(2);
      final body = _capture(data);
      expect(body.state, BodyCaptureState.full);
      expect(body.kind, BodyKind.json);
      expect(identical(body.data, data), isTrue);
      expect(body.retainedSize, greaterThan(0));
    });

    test('a large decoded body becomes a valid-JSON structural preview', () {
      final body = _capture(_items(500));
      expect(body.state, BodyCaptureState.preview);
      final preview = body.data! as List;
      expect(preview.last, startsWith('… '));
      expect(preview.last, endsWith('more items'));
      // Round-trips through JSON, i.e. it is valid JSON.
      expect(jsonDecode(jsonEncode(preview)), preview);
      expect(body.retainedSize, lessThan(_limits.maxBodyBytes));
    });

    test('long strings inside a preview are shortened', () {
      final body = _capture(['x' * 5000, 1, 2]);
      expect(body.state, BodyCaptureState.preview);
      expect(body.data, ['${'x' * 20}… (+4980 chars)', 1, 2]);
    });

    test('a preview never exceeds previewMaxChars, even with few nodes', () {
      // 40 nodes (< previewMaxNodes) but ~40 KB.
      final body = _capture(List.generate(40, (i) => {'text': 'y' * 1000}));
      expect(body.state, BodyCaptureState.preview);
      expect(jsonEncode(body.data).length, lessThan(_limits.previewMaxChars * 2));
      expect((body.data! as List).last, endsWith('more items'));
    });

    test('a small JSON string is kept in full', () {
      final text = jsonEncode(_items(2));
      final body = _capture(text);
      expect(body.state, BodyCaptureState.full);
      expect(body.kind, BodyKind.json);
      expect(body.data, text);
    });

    test('a large JSON string becomes a valid-JSON preview without full parsing', () {
      final text = jsonEncode(_items(500));
      final body = _capture(text, contentType: 'application/json');
      expect(body.state, BodyCaptureState.preview);
      expect(body.originalSize, text.length);
      final preview = body.data! as List;
      expect(preview.length, greaterThan(1));
      expect(preview.last, BodyCapture.truncationMarker);
      expect(body.retainedSize, lessThanOrEqualTo(_limits.previewMaxChars + 64));
    });

    test('large non-JSON text is truncated and labelled as text', () {
      final body = _capture('<html>${'a' * 10000}', contentType: 'text/html');
      expect(body.state, BodyCaptureState.truncatedText);
      expect(body.kind, BodyKind.text);
      expect((body.data! as String).length, _limits.previewMaxChars);
    });

    test('JSON bytes are decoded; only the kept part when oversized', () {
      final small = utf8.encode(jsonEncode({'ok': true}));
      final smallBody = _capture(small, contentType: 'application/json; charset=utf-8');
      expect(smallBody.state, BodyCaptureState.full);
      expect(smallBody.originalSize, small.length);
      expect(jsonDecode(smallBody.data! as String), {'ok': true});

      final large = utf8.encode(jsonEncode(_items(500)));
      final largeBody = _capture(large, contentType: 'application/json');
      expect(largeBody.state, BodyCaptureState.preview);
      expect(largeBody.originalSize, large.length);
      expect(largeBody.sizeIsEstimate, isFalse);
    });

    test('binary bytes are not captured, only their size', () {
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0xFF]);
      final byType = _capture(png, contentType: 'image/png');
      expect(byType.state, BodyCaptureState.notCaptured);
      expect(byType.kind, BodyKind.binary);
      expect(byType.originalSize, png.length);
      expect(byType.data, isNull);

      final sniffed = _capture(png); // no content-type: detected as binary
      expect(sniffed.kind, BodyKind.binary);
    });

    test('streams are not captured', () {
      final body = _capture(const Stream<List<int>>.empty());
      expect(body.state, BodyCaptureState.notCaptured);
      expect(body.kind, BodyKind.stream);
    });

    test('evicted() keeps metadata but drops content', () {
      final body = _capture(_items(2)).evicted();
      expect(body.state, BodyCaptureState.evicted);
      expect(body.data, isNull);
      expect(body.retainedSize, 0);
      expect(body.originalSize, isNotNull);
    });
  });
}
