## 1.1.0

### Breaking changes

- Removed the `bus` parameter of `NetworkTrafficInterceptor` and
  `DebugHttpClient`. Both always log to `NetworkDebugBus.instance`.
- `WsLogEvent` no longer takes a time. Replace
  `WsLogEvent(DateTime.now(), url, type)` with `WsLogEvent(url, type)`.

### Added

- `NetworkDebugBus.initConfiguration()` sets how many HTTP and WebSocket
  entries are kept.
- Tabbed HTTP detail sheet (Overview, Headers, Request, Response). The
  `authorization` header is masked in the Headers tab.

## 1.0.0

- Initial release.
- `NetworkTrafficOverlay`: floating button and draggable, resizable log panel.
- `NetworkTrafficInterceptor`: captures Dio requests.
- `DebugHttpClient`: captures `package:http` requests.
- `NetworkDebugBus`: in-memory log store for HTTP and WebSocket events.
- Filter logs by status, search them, and copy bodies or a cURL command.
- Ping/pong WebSocket messages are ignored.
