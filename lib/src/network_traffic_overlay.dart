import 'dart:async';

import 'package:flutter/material.dart';
import 'details/draggable_debug_overlay.dart';

/// Inserts a floating overlay into the navigator overlay when [enabled].
///
/// [navigatorKey] must be the same key assigned to your app's
/// `MaterialApp.navigatorKey`, so this widget can locate that Navigator's
/// Overlay — and so the log panel can push bottom sheets via that
/// same Navigator (`showModalBottomSheet` requires a context that is a
/// descendant of a real `Navigator`; a bare `Overlay` is not enough):
///
/// ```dart
/// final navigatorKey = GlobalKey<NavigatorState>();
///
/// MaterialApp(
///   navigatorKey: navigatorKey,
///   builder: (context, child) => NetworkTrafficOverlay(
///     enabled: kDebugMode,
///     navigatorKey: navigatorKey,
///     child: child,
///   ),
/// );
/// ```
class NetworkTrafficOverlay extends StatefulWidget {
  /// Whether the floating button and panel are shown.
  ///
  /// The close button of the panel hides both until the app restarts, or until
  /// this changes to `false` and back to `true`.
  final bool enabled;

  /// The key passed to `MaterialApp.navigatorKey`.
  final GlobalKey<NavigatorState> navigatorKey;

  /// The app content, given by `MaterialApp.builder`.
  final Widget? child;

  /// Creates the overlay host.
  const NetworkTrafficOverlay({
    super.key,
    required this.enabled,
    required this.navigatorKey,
    required this.child,
  });

  @override
  State<NetworkTrafficOverlay> createState() => _NetworkTrafficOverlayState();
}

class _NetworkTrafficOverlayState extends State<NetworkTrafficOverlay> {
  OverlayEntry? _overlayEntry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshOverlay(widget.enabled);
    });
  }

  @override
  void didUpdateWidget(NetworkTrafficOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _refreshOverlay(widget.enabled);
    } else if (widget.enabled) {
      _markOverlayNeedsBuild();
    }
  }

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox();

  void _insertOverlay() {
    if (_overlayEntry != null) return; // skip when overlay entry is displayed
    final overlay = widget.navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    _overlayEntry = OverlayEntry(
      builder: (c) => DraggableDebugOverlay(
        navigatorKey: widget.navigatorKey,
        // Enable the WebSocket tab in the overlay panel.
        showWebSocketLogs: true,
        onDisable: _removeOverlay,
        onSheetPushed: _keepOverlayBelow,
      ),
    );
    overlay.insert(_overlayEntry!);
  }

  /// Keeps the overlay below [route], so a detail sheet covers the panel.
  ///
  /// The navigator puts extra overlay entries back on top when a route is pushed
  /// and again when its enter animation ends, so the move is done both times.
  void _keepOverlayBelow(ModalRoute<void> route) {
    _moveOverlayBelow(route);
    route.animation?.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      // Runs after the navigator has reordered its entries, but before the
      // frame is built, so the panel never shows above the sheet.
      scheduleMicrotask(() => _moveOverlayBelow(route));
    });
  }

  /// Moves the overlay within a single frame, which preserves its state.
  void _moveOverlayBelow(ModalRoute<void> route) {
    final entry = _overlayEntry;
    final overlay = widget.navigatorKey.currentState?.overlay;
    if (entry == null || overlay == null || !route.isActive) return;
    // A sheet on another navigator is already above this overlay.
    if (route.navigator?.overlay != overlay) return;
    entry.remove();
    overlay.insert(entry, below: route.overlayEntries.first);
  }

  void _markOverlayNeedsBuild() {
    _overlayEntry?.markNeedsBuild();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _refreshOverlay(bool enabled) {
    if (enabled) {
      _insertOverlay();
    } else {
      _removeOverlay();
    }
  }
}
