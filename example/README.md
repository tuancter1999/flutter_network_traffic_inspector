# network_traffic_inspector example

Sends HTTP requests with Dio and `package:http`, and talks to a WebSocket echo
server, so you can see each kind of log in the overlay.

```sh
flutter run
```

Tap any button, then tap the floating eye icon to open the log panel.

The WebSocket section uses `dart:io`, so it does not work on the web.
