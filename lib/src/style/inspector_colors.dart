import 'package:flutter/material.dart';

import '../network/network_debug_bus.dart';

/// Colors of the inspector UI. Text colors live in `InspectorTextStyles`.
abstract final class InspectorColors {
  /// Detail sheets. The log panel uses it at 95% and the filter menu at 98%.
  static const background = Color(0xFF1E1E1E);

  /// Search field, filter dropdown and raised blocks.
  static const cardColor = Colors.white10;

  /// Track behind the HTTP / WebSocket tabs.
  static const tabBackground = Colors.white24;

  /// Floating button.
  static const floating = Color(0xE64A4A4A);

  /// Control outlines and drag handle.
  static const border = Colors.white24;

  /// Lines between rows.
  static const divider = Colors.white12;

  /// Focused search field.
  static const borderFocus = Colors.white70;

  /// Selected tab indicator.
  static const accent = Colors.white;

  /// Selected menu option and its check icon.
  static const selectColor = Colors.white;

  /// Menu option that is not selected.
  static const unselectColor = Colors.white70;

  /// Buttons of the panel title bar and footer.
  static const iconColor = Colors.white70;

  /// Icon at the start of the search field.
  static const prefixColor = Colors.white54;

  /// Background of a search match in a code block.
  static const highlightColor = Color(0xFFFFD54F);

  /// Text on [highlightColor].
  static const highlightTextColor = Color(0xFF1E1E1E);

  /// Color of an HTTP status. [status] is null while the request is pending
  /// or when it failed without a response.
  static Color statusColor(int? status, {bool hasError = false}) {
    if (hasError && (status == null || status < 400)) {
      return const Color(0xFFFF5252);
    }
    return switch (status) {
      null => const Color(0xB3FFFFFF),
      >= 200 && < 300 => const Color(0xFF69F0AE),
      >= 300 && < 400 => const Color(0xFF40C4FF),
      >= 400 && < 500 => const Color(0xFFFFAB40),
      _ => const Color(0xFFFF5252),
    };
  }

  /// Color of an HTTP method.
  static Color methodColor(String method) => switch (method.toUpperCase()) {
    'GET' => const Color(0xFF40C4FF),
    'POST' => const Color(0xFFB388FF),
    'PUT' => const Color(0xFFFFAB40),
    'PATCH' => const Color(0xFFFF4081),
    'DELETE' => const Color(0xFFFF5252),
    _ => const Color(0xB3FFFFFF),
  };

  /// Color of a WebSocket event.
  static Color wsEventColor(WsEventType type) => switch (type) {
    WsEventType.connect => const Color(0xFF69F0AE),
    WsEventType.send => const Color(0xFFFFAB40),
    WsEventType.recv => const Color(0xFF40C4FF),
    WsEventType.close => const Color(0xB3FFFFFF),
    WsEventType.error => const Color(0xFFFF5252),
    WsEventType.sub => const Color(0xFFE040FB),
    WsEventType.unsub => const Color(0xFFFF4081),
  };
}
