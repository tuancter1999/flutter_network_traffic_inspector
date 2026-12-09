import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:network_traffic_inspector_example/main.dart';

void main() {
  testWidgets('example app renders and the inspector panel opens',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    // NetworkTrafficOverlay inserts its entry in a post-frame callback.
    await tester.pump();

    expect(find.text('network_traffic_inspector example'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);

    // Floating "eye" button is shown (kDebugMode is true under flutter test).
    final eye = find.byIcon(Icons.remove_red_eye_rounded);
    expect(eye, findsOneWidget);

    // Opening it shows the empty HTTP log panel — no network calls are made.
    await tester.tap(eye);
    await tester.pump();
    expect(find.text('No HTTP logs'), findsOneWidget);
    expect(find.text('WebSocket'), findsOneWidget);
  });
}
