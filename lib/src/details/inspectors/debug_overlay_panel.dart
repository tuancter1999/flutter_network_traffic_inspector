import 'dart:async';

import 'package:flutter/material.dart';
import '../../network/network_debug_bus.dart';
import '../../style/inspector_colors.dart';
import '../../style/inspector_text_styles.dart';

part 'http_inspector_logs.dart';
part 'ws_inspector_logs.dart';

typedef OnHttpSelect = Future<void> Function(NetworkTrafficEntry entry);
typedef OnWsSelect = Future<void> Function(WsLogEvent event);

class DebugOverlayPanel extends StatelessWidget {
  final NetworkDebugBus debugBus;
  final OnHttpSelect onHttpSelect;
  final OnWsSelect? onWsSelect;

  /// When `false`, only HTTP logs are shown and the tab bar is hidden.
  final bool showWebSocketLogs;

  DebugOverlayPanel({
    super.key,
    NetworkDebugBus? debugBus,
    required this.onHttpSelect,
    this.onWsSelect,
    this.showWebSocketLogs = true,
  }) : debugBus = debugBus ?? networkDebugBus;

  @override
  Widget build(BuildContext context) {
    if (!showWebSocketLogs) {
      return _HttpInspectorLogs(debugBus: debugBus, onHttpSelect: onHttpSelect);
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: InspectorColors.tabBackground,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const SizedBox(
                height: 32,
                child: TabBar(
                  dividerHeight: 0,
                  isScrollable: false,
                  tabAlignment: TabAlignment.fill,
                  indicator: BoxDecoration(
                    color: InspectorColors.accent,
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorPadding: EdgeInsets.all(2),
                  labelColor: Colors.black,
                  unselectedLabelColor: Colors.white,
                  labelStyle: InspectorTextStyles.tabActive,
                  unselectedLabelStyle: InspectorTextStyles.title,
                  overlayColor: WidgetStatePropertyAll(Colors.transparent),
                  labelPadding: EdgeInsets.symmetric(horizontal: 8),
                  tabs: [
                    Tab(child: Center(child: Text('HTTP'))),
                    Tab(child: Center(child: Text('WebSocket'))),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _HttpInspectorLogs(debugBus: debugBus, onHttpSelect: onHttpSelect),
                _WsInspectorLogs(debugBus: debugBus, onWsSelect: onWsSelect),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterOption<T> {
  final T value;
  final String label;

  const _FilterOption(this.value, this.label);
}

enum _HttpFilter { all, success, error }

class _FilterDropdown<T> extends StatefulWidget {
  final T value;
  final ValueChanged<T> onChanged;
  final List<_FilterOption<T>> options;

  const _FilterDropdown({
    required this.value,
    required this.onChanged,
    required this.options,
  });

  @override
  State<_FilterDropdown<T>> createState() => _FilterDropdownState<T>();
}

class _FilterDropdownState<T> extends State<_FilterDropdown<T>> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;

  void _toggleDropdown() {
    if (_overlayEntry == null) {
      _overlayEntry = _createOverlayEntry();
      Overlay.of(context, rootOverlay: true).insert(_overlayEntry!);
    } else {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
  }

  OverlayEntry _createOverlayEntry() {
    final RenderBox box = context.findRenderObject() as RenderBox;
    final size = box.size;

    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _toggleDropdown,
            ),
          ),
          CompositedTransformFollower(
            link: _layerLink,
            offset: Offset(0, size.height + 4),
            showWhenUnlinked: false,
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(minWidth: 110),
                decoration: BoxDecoration(
                  color: InspectorColors.background.withValues(alpha: 0.98),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: InspectorColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: widget.options.map((option) {
                    final isSelected = option.value == widget.value;
                    return InkWell(
                      onTap: () {
                        widget.onChanged(option.value);
                        _toggleDropdown();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.start,
                          spacing: 8.0,
                          children: [
                            Text(
                              option.label,
                              style: isSelected
                                ? InspectorTextStyles.caption
                                      .copyWith(color: InspectorColors.selectColor)
                                : InspectorTextStyles.hintText.copyWith(color: InspectorColors.unselectColor),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check,
                                size: 14,
                                color: InspectorColors.selectColor,
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(
        onTap: _toggleDropdown,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            color: InspectorColors.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: InspectorColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.options.firstWhere((o) => o.value == widget.value).label,
                style: InspectorTextStyles.hintText.copyWith(color: Colors.white),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_drop_down, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  const _LogSearchField({required this.controller, this.hintText = 'Search'});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: InspectorTextStyles.hintText.copyWith(color: Colors.white),
      decoration: InputDecoration(
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 8, right: 3),
          child: Icon(Icons.search, color: InspectorColors.prefixColor, size: 14),
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 20,
          minHeight: 24,
        ),
        hintText: hintText,
        hintStyle: InspectorTextStyles.hintText,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        filled: true,
        fillColor: InspectorColors.cardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: InspectorColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: InspectorColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: InspectorColors.borderFocus),
        ),
      ),
    );
  }
}

enum _WsFilter { all, success, error }

/// Rounded label with a tinted fill and an outline in the same color.
class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final TextStyle style;
  final double horizontalPadding;

  const _Pill(
    this.text,
    this.color, {
    this.style = InspectorTextStyles.caption,
    this.horizontalPadding = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: color.a * 0.2),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: style.copyWith(color: color)),
    );
  }
}

/// A row of the log lists, separated by a line at the bottom.
class _LogTile extends StatelessWidget {
  final VoidCallback onTap;
  final List<Widget> children;

  const _LogTile({required this.onTap, required this.children});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: InspectorColors.divider)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: children,
        ),
      ),
    );
  }
}
