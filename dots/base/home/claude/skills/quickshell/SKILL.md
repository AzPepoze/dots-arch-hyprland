---
name: quickshell
description: Facts and fixes for QuickShell and Qt Quick QML (lists, text, layouts, singletons, hot reload). Use when writing, debugging or profiling QML, or when a QuickShell shell freezes, stalls or fails to reload.
---

# quickshell

Proven facts, one per bullet. Seen on QuickShell 0.3.2 with Qt 6.12.1 unless noted.

## Lists

- `positionViewAtEnd()` on a `ListView` while its rows still change height can lock up the whole shell.
  - Proved: same test, 19 of 20 IPC calls failed with the jump, 0 of 20 without it.
  - Fix: `verticalLayoutDirection: ListView.BottomToTop` with the newest row first, so the list rests on the newest row by itself.
- A `BottomToTop` list does not keep its bottom edge when the list itself is resized. Store the distance from the newest row and restore it after a resize.
- An `add` animation on rows that change height leaves rows overlapping. Proved: gone when the animation was switched off.
- A `remove: Transition` with an empty `animations` list leaves every second visible row on screen when the model is cleared.
  - Proved: 4 rows, clear, 2 rows stayed; 0 stayed with `enabled: false` on the transition.
  - Fix: switch a transition off with `enabled`, never with an empty `animations` list.

## Text

- Qt's markdown draws `_x_` as underline, not italic. Convert it to `*x*` first.
- `Text.ProportionalHeight` multiplies the font's own line height, not the pixel size. Use `Text.FixedHeight` for an exact line height.
- A binding on a text box's text is still the old value inside that box's own `onTextChanged`. Read `text` directly there.

## Layouts and singletons

- A layout nested in a layout fills by default. Set `Layout.fillWidth` / `Layout.fillHeight` to `false` to stop it.
- An item whose `implicitHeight` comes from a `Row`/`Column` must not give its own height to that row's children. It grows forever: 100% CPU, no log line.
- A singleton loads only when something first reads it. Work that must run at shell start needs a reference from a file that always loads.

## Hot reload

- A reload that starts while git is still writing files can fail with `<Type> is not a type`; the old version keeps running. Touch `shell.qml` to reload again.
- Adding an inline `component Foo: Item {}` to a file that is already loaded failed every hot reload with `Foo is not a type`, while a fresh start loaded it. Put the component in its own file.
- Once a version has loaded, touching a file without changing its content does not reload. Change the content (add a blank line, then remove it).
- `qs ipc call` can print "Target not found" and still exit 0. Check the output, not the exit code.
