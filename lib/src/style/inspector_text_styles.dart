import 'package:flutter/painting.dart';

/// Text styles of the inspector UI.
///
/// Each style carries its most common color; use [TextStyle.copyWith] for the
/// other cases.
abstract final class InspectorTextStyles {
  /// Endpoint at the top of the HTTP detail sheet.
  static const header = TextStyle(
    color: Color(0xFFFFFFFF),
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 22 / 16,
  );

  /// Panel title and unselected tabs.
  static const title = TextStyle(
    color: Color(0xB3FFFFFF),
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
  );

  /// Selected tab.
  static const tabActive = TextStyle(
    color: Color(0xFFFFFFFF),
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 20 / 14,
  );

  /// Empty state.
  static const body = TextStyle(
    color: Color(0xB3FFFFFF),
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
  );

  /// WebSocket data in the list.
  static const body2 = TextStyle(
    color: Color(0xFFFFFFFF),
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 16 / 12,
  );

  /// Section titles such as "Request headers", "Info" and "Data".
  static const section = TextStyle(
    color: Color(0xFFFFFFFF),
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 18 / 13,
    letterSpacing: 0.2,
  );

  /// Key column of key-value rows.
  static const label = TextStyle(
    color: Color(0xB3FFFFFF),
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 18 / 13,
  );

  /// Code block content.
  static const bodyCode = TextStyle(
    color: Color(0xFFB8F0CF),
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 20 / 13,
  );

  /// Values, chips, buttons, pills, list URLs and meta text.
  static const caption = TextStyle(
    color: Color(0xB3FFFFFF),
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 16 / 12,
  );

  /// Dropdown, search field and menu options.
  static const hintText = TextStyle(
    color: Color(0x62FFFFFF),
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
  );

  /// WebSocket event pill. Its color follows the event type, so none is set.
  static const caption2 = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: Color(0xB3FFFFFF),
    height: 14 / 10,
  );
}
