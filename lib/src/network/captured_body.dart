import 'dart:convert';

import 'package:flutter/foundation.dart';

/// What kind of content a [CapturedBody] holds.
enum BodyKind {
  /// No body.
  none,

  /// JSON (decoded `Map`/`List`, or JSON text).
  json,

  /// Plain text that is not JSON.
  text,

  /// Binary content (images, files, ...). Never retained.
  binary,

  /// Multipart / form data, described as fields and file metadata.
  form,

  /// Streamed body. Never retained.
  stream,
}

/// How much of the original body a [CapturedBody] retains.
enum BodyCaptureState {
  /// The original body is retained in full.
  full,

  /// The body was larger than [BodyCaptureLimits.maxBodyBytes] and was reduced
  /// structurally. [CapturedBody.data] is still **valid JSON** (`Map`/`List`),
  /// with markers starting with `…` where content was left out.
  preview,

  /// Text that was larger than [BodyCaptureLimits.maxBodyBytes] and could not
  /// be reduced as JSON. [CapturedBody.data] is the beginning of the text.
  truncatedText,

  /// The content was intentionally not captured (binary or streamed bodies).
  notCaptured,

  /// The content was dropped later to stay within
  /// [BodyCaptureLimits.maxTotalBodyBytes].
  evicted,
}

/// Limits applied when capturing request/response bodies.
@immutable
class BodyCaptureLimits {
  const BodyCaptureLimits({
    this.maxBodyBytes = 1024 * 1024,
    this.maxTotalBodyBytes = 16 * 1024 * 1024,
    this.previewMaxChars = 64 * 1024,
    this.previewMaxNodes = 2000,
    this.previewMaxStringLength = 1000,
  })  : assert(maxBodyBytes > 0),
        assert(maxTotalBodyBytes > 0),
        assert(previewMaxChars > 0),
        assert(previewMaxNodes > 0),
        assert(previewMaxStringLength > 0);

  /// Bodies up to this (approximate) size are kept in full.
  final int maxBodyBytes;

  /// Approximate total size of all retained bodies. When exceeded, the bodies
  /// of the oldest entries are evicted (their metadata is kept).
  final int maxTotalBodyBytes;

  /// Maximum size of the preview built from an oversized JSON/text body.
  final int previewMaxChars;

  /// Maximum number of JSON nodes kept in the preview of an oversized,
  /// already-decoded body.
  final int previewMaxNodes;

  /// Longer strings inside a preview are shortened to this length.
  final int previewMaxStringLength;
}

/// An immutable, size-bounded snapshot of a request or response body.
///
/// Create one with [BodyCapture.capture] (or `NetworkDebugBus.captureBody`,
/// which applies the bus's limits).
@immutable
class CapturedBody {
  const CapturedBody._({
    required this.kind,
    required this.state,
    this.data,
    this.originalSize,
    this.sizeIsEstimate = false,
    this.contentType,
    this.retainedSize = 0,
  });

  /// A body whose content is intentionally not captured (e.g. a stream).
  const CapturedBody.notCaptured(
    this.kind, {
    this.originalSize,
    this.contentType,
  })  : state = BodyCaptureState.notCaptured,
        data = null,
        sizeIsEstimate = false,
        retainedSize = 0;

  /// No body.
  static const CapturedBody none =
      CapturedBody._(kind: BodyKind.none, state: BodyCaptureState.full);

  final BodyKind kind;
  final BodyCaptureState state;

  /// The retained content:
  /// * [BodyCaptureState.full]: the original `String`, `Map` or `List`.
  ///   Decoded objects are kept by reference, not copied.
  /// * [BodyCaptureState.preview]: a reduced, valid-JSON `Map`/`List`.
  /// * [BodyCaptureState.truncatedText]: the beginning of the text.
  /// * otherwise `null`.
  final Object? data;

  /// Size of the original body in bytes, when known. `null` when the body was
  /// only known to exceed [BodyCaptureLimits.maxBodyBytes].
  final int? originalSize;

  /// `true` when [originalSize] is an approximation (decoded objects, strings).
  final bool sizeIsEstimate;

  final String? contentType;

  /// Approximate number of bytes this snapshot keeps in memory. Counted
  /// against [BodyCaptureLimits.maxTotalBodyBytes].
  final int retainedSize;

  bool get isEmpty => kind == BodyKind.none;

  /// `true` when [data] is the complete original body.
  bool get isComplete => state == BodyCaptureState.full;

  /// A copy without content, used when the memory budget is exceeded.
  CapturedBody evicted() {
    if (retainedSize == 0) return this;
    return CapturedBody._(
      kind: kind,
      state: BodyCaptureState.evicted,
      originalSize: originalSize,
      sizeIsEstimate: sizeIsEstimate,
      contentType: contentType,
    );
  }

  @override
  String toString() =>
      'CapturedBody($kind, $state, size: $originalSize, retained: $retainedSize)';
}

/// Turns arbitrary body objects into bounded [CapturedBody] snapshots.
///
/// The cost of capturing is bounded by the limits, not by the body size:
/// * decoded `Map`/`List` bodies are measured with a walk that stops as soon as
///   [BodyCaptureLimits.maxBodyBytes] is exceeded, then reduced structurally;
/// * oversized JSON text is cut at the last complete value inside the first
///   [BodyCaptureLimits.previewMaxChars] characters and its open brackets are
///   closed, so the preview is still valid JSON — without parsing the rest.
abstract final class BodyCapture {
  static CapturedBody capture(
    Object? data, {
    String? contentType,
    BodyKind? kind,
    BodyCaptureLimits limits = const BodyCaptureLimits(),
  }) {
    if (data == null) return CapturedBody.none;
    if (data is CapturedBody) return data;
    if (data is Stream) {
      return CapturedBody.notCaptured(BodyKind.stream, contentType: contentType);
    }
    if (data is List<int>) {
      return _fromBytes(data, contentType, kind, limits);
    }
    if (data is String) {
      return _fromString(data, contentType, kind, limits,
          originalSize: data.length, sizeIsEstimate: true);
    }
    if (data is Map || data is List) {
      return _fromObject(data, contentType, kind ?? BodyKind.json, limits);
    }
    return _fromString(data.toString(), contentType, kind ?? BodyKind.text,
        limits,
        originalSize: null, sizeIsEstimate: true);
  }

  // ── bytes ──────────────────────────────────────────────────────────────────

  static CapturedBody _fromBytes(
    List<int> bytes,
    String? contentType,
    BodyKind? kind,
    BodyCaptureLimits limits,
  ) {
    if (bytes.isEmpty) return CapturedBody.none;
    final textual = contentType == null
        ? _looksLikeUtf8(bytes)
        : _isTextualContentType(contentType);
    if (!textual) {
      return CapturedBody.notCaptured(BodyKind.binary,
          originalSize: bytes.length, contentType: contentType);
    }
    final decoder = const Utf8Decoder(allowMalformed: true);
    if (bytes.length <= limits.maxBodyBytes) {
      return _fromString(decoder.convert(bytes), contentType, kind, limits,
          originalSize: bytes.length, sizeIsEstimate: false);
    }
    // Only the beginning is decoded — the rest of the body is never touched.
    final end = limits.previewMaxChars < bytes.length ? limits.previewMaxChars : bytes.length;
    final head = decoder.convert(bytes, 0, end);
    return _oversizedText(head, contentType, kind, limits,
        originalSize: bytes.length, sizeIsEstimate: false);
  }

  // ── strings ────────────────────────────────────────────────────────────────

  static CapturedBody _fromString(
    String text,
    String? contentType,
    BodyKind? kind,
    BodyCaptureLimits limits, {
    required int? originalSize,
    required bool sizeIsEstimate,
  }) {
    if (text.isEmpty) return CapturedBody.none;
    final resolvedKind = kind ?? (_looksLikeJson(text, contentType) ? BodyKind.json : BodyKind.text);
    if (text.length <= limits.maxBodyBytes) {
      return CapturedBody._(
        kind: resolvedKind,
        state: BodyCaptureState.full,
        data: text,
        originalSize: originalSize,
        sizeIsEstimate: sizeIsEstimate,
        contentType: contentType,
        retainedSize: text.length,
      );
    }
    final head = text.substring(0, limits.previewMaxChars.clamp(0, text.length));
    return _oversizedText(head, contentType, resolvedKind, limits,
        originalSize: originalSize, sizeIsEstimate: sizeIsEstimate);
  }

  static CapturedBody _oversizedText(
    String head,
    String? contentType,
    BodyKind? kind,
    BodyCaptureLimits limits, {
    required int? originalSize,
    required bool sizeIsEstimate,
  }) {
    final isJson = kind == BodyKind.json || (kind == null && _looksLikeJson(head, contentType));
    if (isJson) {
      final repaired = repairTruncatedJson(head);
      if (repaired != null) {
        return CapturedBody._(
          kind: BodyKind.json,
          state: BodyCaptureState.preview,
          data: jsonDecode(repaired),
          originalSize: originalSize,
          sizeIsEstimate: sizeIsEstimate,
          contentType: contentType,
          retainedSize: repaired.length,
        );
      }
    }
    return CapturedBody._(
      kind: isJson ? BodyKind.json : (kind ?? BodyKind.text),
      state: BodyCaptureState.truncatedText,
      data: head,
      originalSize: originalSize,
      sizeIsEstimate: sizeIsEstimate,
      contentType: contentType,
      retainedSize: head.length,
    );
  }

  // ── decoded objects ────────────────────────────────────────────────────────

  static CapturedBody _fromObject(
    Object data,
    String? contentType,
    BodyKind kind,
    BodyCaptureLimits limits,
  ) {
    final size = _approxJsonSize(data, limit: limits.maxBodyBytes);
    if (size != null) {
      return CapturedBody._(
        kind: kind,
        state: BodyCaptureState.full,
        data: data,
        originalSize: size,
        sizeIsEstimate: true,
        contentType: contentType,
        retainedSize: size,
      );
    }
    final preview = _Shrinker(
      maxNodes: limits.previewMaxNodes,
      maxChars: limits.previewMaxChars,
      maxStringLength: limits.previewMaxStringLength,
    ).shrink(data);
    return CapturedBody._(
      kind: kind,
      state: BodyCaptureState.preview,
      data: preview,
      contentType: contentType,
      retainedSize: _approxJsonSize(preview) ?? limits.previewMaxChars,
    );
  }

  // ── JSON repair ────────────────────────────────────────────────────────────

  /// Marker added where a truncated JSON text was cut.
  static const String truncationMarker = '… truncated';

  /// Turns the beginning of a JSON document into valid JSON: cuts it after
  /// the last complete value and closes every bracket that is still open,
  /// adding [truncationMarker] where content was left out.
  ///
  /// Runs in O(prefix.length). Returns `null` when [prefix] is not the
  /// beginning of a JSON object/array, or when no complete value fits.
  @visibleForTesting
  static String? repairTruncatedJson(String prefix) {
    final stack = <int>[]; // '[' or '{' code units
    var inString = false;
    var escaped = false;
    var cut = -1; // prefix[0, cut) can be closed into valid JSON
    var cutDepth = 0; // stack.length at [cut]

    for (var i = 0; i < prefix.length; i++) {
      final c = prefix.codeUnitAt(i);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (c == _backslash) {
          escaped = true;
        } else if (c == _quote) {
          inString = false;
        }
        continue;
      }
      switch (c) {
        case _quote:
          inString = true;
        case _openBrace || _openBracket:
          stack.add(c);
          cut = i + 1;
          cutDepth = stack.length;
        case _closeBrace || _closeBracket:
          if (stack.isEmpty) return null;
          final open = stack.removeLast();
          if ((open == _openBrace) != (c == _closeBrace)) return null;
          if (stack.isEmpty) {
            // The document ended inside the prefix. Anything after it (e.g.
            // NDJSON) cannot be shown as one JSON value without hiding data.
            if (prefix.substring(i + 1).trim().isNotEmpty) return null;
            return _validJsonOrNull(prefix.substring(0, i + 1));
          }
          cut = i + 1;
          cutDepth = stack.length;
        case _comma:
          if (stack.isEmpty) return null;
          cut = i;
          cutDepth = stack.length;
        default:
          if (stack.isEmpty && !_isWhitespace(c)) return null; // not an object/array
      }
    }
    if (cut < 0) return null;

    final out = StringBuffer(prefix.substring(0, cut));
    final container = stack[cutDepth - 1];
    final isEmptyContainer = _lastNonWhitespace(prefix, cut) == container;
    if (!isEmptyContainer) out.write(',');
    out.write(container == _openBracket
        ? '"$truncationMarker"'
        : '"…": "$truncationMarker"');
    for (var d = cutDepth - 1; d >= 0; d--) {
      out.writeCharCode(stack[d] == _openBrace ? _closeBrace : _closeBracket);
    }
    return _validJsonOrNull(out.toString());
  }

  static String? _validJsonOrNull(String text) {
    try {
      jsonDecode(text);
      return text;
    } on FormatException {
      return null;
    }
  }

  static int? _lastNonWhitespace(String s, int end) {
    for (var i = end - 1; i >= 0; i--) {
      final c = s.codeUnitAt(i);
      if (!_isWhitespace(c)) return c;
    }
    return null;
  }

  // ── helpers ────────────────────────────────────────────────────────────────

  /// Approximate serialized JSON size of [value]. Stops walking and returns
  /// `null` as soon as the size exceeds [limit], so the cost is bounded by
  /// [limit] rather than by the size of [value].
  static int? _approxJsonSize(Object? value, {int? limit}) {
    var size = 0;
    bool walk(Object? v, int depth) {
      if (depth > 256) return false;
      if (v is String) {
        size += v.length + 2;
      } else if (v is Map) {
        size += 2;
        for (final e in v.entries) {
          size += e.key.toString().length + 4;
          if (!walk(e.value, depth + 1)) return false;
        }
      } else if (v is List) {
        size += 2;
        for (final e in v) {
          size += 1;
          if (!walk(e, depth + 1)) return false;
        }
      } else {
        size += 8;
      }
      return limit == null || size <= limit;
    }

    return walk(value, 0) ? size : null;
  }

  static bool _looksLikeJson(String text, String? contentType) {
    if (contentType != null && contentType.toLowerCase().contains('json')) {
      return true;
    }
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (_isWhitespace(c)) continue;
      return c == _openBrace || c == _openBracket;
    }
    return false;
  }

  static bool _isTextualContentType(String contentType) {
    final ct = contentType.toLowerCase();
    return ct.startsWith('text/') ||
        ct.contains('json') ||
        ct.contains('xml') ||
        ct.contains('javascript') ||
        ct.contains('x-www-form-urlencoded') ||
        ct.contains('graphql') ||
        ct.contains('yaml');
  }

  /// Checks only the first bytes, so the cost does not depend on body size.
  static bool _looksLikeUtf8(List<int> bytes) {
    final end = bytes.length < 1024 ? bytes.length : 1024;
    // A multi-byte character may be split at [end]: retry a few bytes earlier.
    for (var trim = 0; trim < 4 && end - trim > 0; trim++) {
      try {
        final text = utf8.decode(bytes.sublist(0, end - trim));
        return !text.codeUnits.any((c) => c < 0x20 && !_isWhitespace(c));
      } on FormatException {
        if (end == bytes.length) return false;
      }
    }
    return false;
  }

  static bool _isWhitespace(int c) =>
      c == 0x20 || c == 0x0A || c == 0x0D || c == 0x09;

  static const int _quote = 0x22; // "
  static const int _backslash = 0x5C; // \
  static const int _comma = 0x2C; // ,
  static const int _openBrace = 0x7B; // {
  static const int _closeBrace = 0x7D; // }
  static const int _openBracket = 0x5B; // [
  static const int _closeBracket = 0x5D; // ]
}

/// Builds a reduced copy of a decoded JSON value. The result is always valid
/// JSON: left-out content is replaced by marker strings starting with `…`.
class _Shrinker {
  _Shrinker({
    required this.maxNodes,
    required this.maxChars,
    required this.maxStringLength,
  });

  final int maxNodes;
  final int maxChars;
  final int maxStringLength;
  static const int _maxDepth = 32;
  int _nodes = 0;
  int _chars = 0; // approximate serialized size of the output so far

  bool get _full => _nodes >= maxNodes || _chars >= maxChars;

  Object? shrink(Object? value, [int depth = 0]) {
    _nodes++;
    if (value is String) {
      final kept = value.length <= maxStringLength
          ? value
          : '${value.substring(0, maxStringLength)}… (+${value.length - maxStringLength} chars)';
      _chars += kept.length + 2;
      return kept;
    }
    if (value is List) {
      _chars += 2;
      if (depth >= _maxDepth) return '… [${value.length} items]';
      final out = <Object?>[];
      for (final item in value) {
        if (_full) {
          out.add('… ${value.length - out.length} more items');
          break;
        }
        _chars += 1;
        out.add(shrink(item, depth + 1));
      }
      return out;
    }
    if (value is Map) {
      _chars += 2;
      if (depth >= _maxDepth) return '… {${value.length} keys}';
      final out = <String, Object?>{};
      for (final entry in value.entries) {
        if (_full) {
          out['…'] = '${value.length - out.length} more keys';
          break;
        }
        final key = entry.key.toString();
        _chars += key.length + 4;
        out[key] = shrink(entry.value, depth + 1);
      }
      return out;
    }
    _chars += 8;
    if (value == null || value is num || value is bool) return value;
    return value.toString();
  }
}
