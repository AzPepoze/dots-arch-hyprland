---
name: x11-ui-testing
description: Facts about driving and checking desktop apps on X11 or Xvfb with xdotool, xprop and screenshots. Use when writing a UI test harness or when a click, close or icon check gives a wrong result.
---

# x11-ui-testing

Proven facts, one per bullet, seen on Arch with Xvfb.

- `xdotool windowquit` does not send `WM_DELETE_WINDOW`, so the app's close handler does not run. Send that client message yourself.
- `xprop` cuts long values: `_NET_WM_ICON` looks empty. Use `xprop -len 8000000`.
- Positions change when a panel opens or a toolbar wraps. After such a step, take the click positions from a new screenshot.
- A list under the pointer can take the wheel, so a page that stops scrolling at the same spot in every run is an app bug, not a harness one.
