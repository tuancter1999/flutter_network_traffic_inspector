# network_traffic_inspector

[![pub version](https://img.shields.io/pub/v/network_traffic_inspector.svg)](https://pub.dev/packages/network_traffic_inspector)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/tuancter1999/flutter_network_traffic_inspector/blob/master/LICENSE)

A draggable, floating HTTP and WebSocket debug overlay for Flutter apps.
Inspect network traffic inside the running app, with no proxy or desktop tool.

## Features

- 🌐 **HTTP log**: method, status, duration, URL, headers, and request and response bodies.
- 🧩 **Dio and `package:http`**: one interceptor or one client wrapper to set up.
- 🔌 **WebSocket log**: record connect, send, receive, close, error, subscribe and unsubscribe events from any WebSocket client.
- 🔎 **Filter and search**: by success or error, by URL, and by data for WebSocket events.
- 📋 **Copy**: any body, or an HTTP request as a cURL command.
- 🖱️ **Draggable and resizable**: drag the floating button anywhere and it snaps to the left or right screen edge. Move the panel up or down and resize its height.
- 👁️ **Show and hide**: tap the floating button to open the panel, and collapse it back to the button from within the panel.
- 🛑 **Disable**: Show|Hide the NetworkTrafficOverlay.
- 💾 **Bounded memory**: only the latest entries are kept, and you choose how many.

## Platform support

| Android | iOS | Linux | macOS | Web | Windows |
|:---:|:---:|:---:|:---:|:---:|:---:|
| ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

Requires Flutter 3.27.0 or later.

## Installation

```sh
flutter pub add network_traffic_inspector
```

Or add it to `pubspec.yaml`:

```yaml
dependencies:
  network_traffic_inspector: ^1.1.0
```

Then import it:

```dart
import 'package:network_traffic_inspector/network_traffic_inspector.dart';
```

## Usage

### 1. Configure (optional)

Skip this step if the defaults suit you. Otherwise, set how many entries are
kept in `main()`, before `runApp()`:

```dart
void main() {
  NetworkDebugBus.initConfiguration(maxLengthHttp: 80, maxLengthWs: 250);
  runApp(const MyApp());
}
```

| Parameter | Default | Description |
|---|---|---|
| `maxLengthHttp` | `80` | HTTP entries kept. The oldest are dropped first. |
| `maxLengthWs` | `250` | WebSocket events kept. The oldest are dropped first. |

> **Call `initConfiguration` only once.** Each call replaces the whole
> configuration: a parameter you leave out goes back to its default.

### 2. Add the overlay

<img src="doc/images/overlay_panel.jpg" width="300" alt="Floating log panel over an app, listing HTTP requests with method, status and duration">

*Images in this README are design previews. Some fields and values differ from
the current version.*

A floating eye button appears over your app. Tap it to open the log panel.

Give `NetworkTrafficOverlay` the same `navigatorKey` as your `MaterialApp`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:network_traffic_inspector/network_traffic_inspector.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      builder: (context, child) => NetworkTrafficOverlay(
        enabled: kDebugMode,
        navigatorKey: navigatorKey,
        child: child,
      ),
      home: const Scaffold(body: Center(child: Text('Your app'))),
    );
  }
}
```

### 3. Capture HTTP requests

<img src="doc/images/http_detail_1.jpg" width="24%" alt="HTTP detail sheet open on the Overview tab for a POST request with status 201"> <img src="doc/images/http_detail_2.jpg" width="24%" alt="Headers tab listing request and response headers, with the authorization value masked"> <img src="doc/images/http_detail_3.jpg" width="24%" alt="Request tab showing a formatted JSON request body with a copy button"> <img src="doc/images/http_detail_4.jpg" width="24%" alt="Response tab showing a formatted JSON response body with a copy button">

Tap a request in the **HTTP** tab to see its overview, headers, request and response.

With [Dio](https://pub.dev/packages/dio):

```dart
final dio = Dio();
if (kDebugMode) {
  dio.interceptors.add(NetworkTrafficInterceptor());
}
```

With [http](https://pub.dev/packages/http) (`import 'package:http/http.dart' as http;`):

```dart
final http.Client client = kDebugMode ? DebugHttpClient() : http.Client();
```

`DebugHttpClient` reads the whole response before returning it, so it is not
suited to endpoints that stream without ending.

### 4. Log WebSocket events

<img src="doc/images/ws_detail_1.jpg" width="24%" alt="WebSocket detail sheet showing the type, URL, time and JSON data of a received message"> <img src="doc/images/ws_detail_2.jpg" width="24%" alt="WebSocket detail sheet showing an error event and its message">

Tap an event in the **WebSocket** tab to see its details.

WebSocket traffic is not captured automatically. Call `addWs` where your code
connects, sends, receives and closes:

```dart
const url = 'wss://ws.postman-echo.com/raw';
final bus = NetworkDebugBus.instance;

bus.addWs(WsLogEvent(url, WsEventType.connect));
bus.addWs(WsLogEvent(url, WsEventType.send, data: '{"event":"greeting"}'));
bus.addWs(WsLogEvent(url, WsEventType.recv, data: '{"event":"welcome"}'));
bus.addWs(WsLogEvent(url, WsEventType.close));
```

Ping and pong messages are ignored.

See the [example app](https://github.com/tuancter1999/flutter_network_traffic_inspector/tree/master/example)
for a complete setup.

## API overview

| `NetworkTrafficOverlay` parameter | Description |
|---|---|
| `enabled` | Whether the floating button and panel are shown. After **X** is tapped, set it to `false` and back to `true` to show them again. |
| `navigatorKey` | The key passed to `MaterialApp.navigatorKey`. |
| `child` | The `child` given by `MaterialApp.builder`. |

| Other API | Description |
|---|---|
| `NetworkTrafficInterceptor()` | Dio interceptor that logs requests. |
| `DebugHttpClient({http.Client? inner})` | `http.Client` that logs requests and sends them through `inner`. |
| `NetworkDebugBus.initConfiguration()` | Sets how many entries are kept. Call it once, before `runApp()`. |
| `NetworkDebugBus.instance` | The log store: `http`, `ws`, `addWs()`, `clear()`. For other HTTP clients, use `startRequest()` and `completeRequest()`. |

## Sensitive data

Logs stay in memory and are never sent anywhere or written to disk. They do hold
full headers and bodies. The Headers tab masks the `authorization` value, but
**a copied cURL command contains the real one**, so check it before sharing.

`enabled: false` and the **X** button only hide the overlay. To stop capturing in release builds,
also guard the interceptor, client and `addWs` calls with `kDebugMode`.

## Additional information

- Report bugs and request features in the [issue tracker](https://github.com/tuancter1999/flutter_network_traffic_inspector/issues).
- Pull requests are welcome. Run `flutter analyze` and `flutter test` before opening one.
- Released under the [MIT License](https://github.com/tuancter1999/flutter_network_traffic_inspector/blob/master/LICENSE).
