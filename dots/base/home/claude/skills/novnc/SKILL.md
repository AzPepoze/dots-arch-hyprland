---
name: novnc
description: Facts about noVNC (@novnc/novnc) in a bundled web app, and relaying VNC over the ws Node library. Use when adding a VNC screen to a web page, or when a WebSocket relay hangs on close.
---

# noVNC

## Bundling (1.7.0)

- Vite needs build target `es2022`, for both `build.target` and `optimizeDeps.esbuildOptions.target`. Seen with: `vite build`.
- `new RFB(element, socket)` takes an already open or opening `WebSocket`, so the page can pick the sub-protocols and read the close code from the socket's own `close` event.

## Hiding the VNC password from the browser

- A relay on the VNC side can log in to the real VNC server itself, and offer the browser security type `None` (1). noVNC connects without asking for a password. Seen with: a browser run against x11vnc with a password.

## Relaying with `ws` (Node)

- A paused socket (`ws.pause()`) cannot read the peer's close reply. Call `ws.resume()` before `ws.close(code)`, or the close hangs until its timeout.
- A message above `maxPayload` closes the socket with code 1009 and emits `error`. Without an `error` handler, that stops the Node process.
