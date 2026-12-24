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

- A `GridView`/`ListView` with `reuseItems: true` leaves a pooled delegate on screen when a `move`/`displaced` transition was moving it.
  - Proved: 9 stray cards in 2 of 2 runs; 0 with `reuseItems: false`, 0 with the transitions off.
  - Fix that keeps both: hide it in `GridView.onPooled`, show it in `GridView.onReused`.
- `GridView.onPooled`/`onReused` fire only on the delegate's root item, not on an item inside it.

## Scrolling

- `event.accepted = false` in `WheelHandler.onWheel` does not pass the wheel on. `blocking` (Qt 6.3+, default true) stops everything behind the handler.
  - An inner list that cannot scroll further must call the outer page's scroll function itself.
  - Source: https://doc.qt.io/qt-6/qml-qtquick-wheelhandler.html, and a before/after run.
- A `ScrollBar` from `QtQuick.Templates` has no implicit size, so it draws 0 px wide. Set `implicitWidth`/`implicitHeight` from the content, and give a standalone bar its anchors.

## Text

- Qt's markdown draws `_x_` as underline, not italic. Convert it to `*x*` first.
- `Text.ProportionalHeight` multiplies the font's own line height, not the pixel size. Use `Text.FixedHeight` for an exact line height.
- A binding on a text box's text is still the old value inside that box's own `onTextChanged`. Read `text` directly there.
- A `TextField` from `QtQuick.Templates` with vertical padding cuts off its text when it is shorter than its implicit height. Set the vertical padding to 0.

- `linkColor` has no effect with `Text.RichText`: links turn the default dark blue. Use `Text.StyledText`.
  - Proved: the same text was dark blue as RichText and in the set colour as StyledText (screenshots).

## Layouts and singletons

- A `Row` or `Column` skips and hides a child whose width or height is 0, with no warning. Its `x` stays 0.
  - Seen with a plain `Item` wrapper that had a width but no height: everything inside it was invisible.
  - Fix: give the wrapper a real height, for example from its sibling label.
  - Source: https://doc.qt.io/qt-6/qml-qtquick-row.html
- A layout nested in a layout fills by default. Set `Layout.fillWidth` / `Layout.fillHeight` to `false` to stop it.
- An item whose `implicitHeight` comes from a `Row`/`Column` must not give its own height to that row's children. It grows forever: 100% CPU, no log line.
- A singleton loads only when something first reads it. Work that must run at shell start needs a reference from a file that always loads.
- A file in the same folder (its `qmldir`) wins over an imported singleton with the same name, so calls fail only at run time (`x is not a function`). Import with a name: `import Some.Module as Shared`, then `Shared.Strings`.

- A function named like a built-in property of the base type (`verticalPadding` on a `Button`) is not callable: `TypeError` at run time, and the binding keeps its default. Pick another name.

## Windows

- A Qt Quick window gets its alpha channel once, when its swapchain is created. Start with `color: "transparent"` and draw the background in a `Rectangle`; its opacity can then change without a restart.
  - Source: `ensureRhi()` in https://raw.githubusercontent.com/qt/qtdeclarative/6.12/src/quick/scenegraph/qsgthreadedrenderloop.cpp

## Hot reload

- A reload that starts while git is still writing files can fail with `<Type> is not a type`; the old version keeps running. Trigger another reload as below.
- Adding an inline `component Foo: Item {}` to a file that is already loaded failed every hot reload with `Foo is not a type`, while a fresh start loaded it. Put the component in its own file.
- To trigger a reload, change the content of `shell.qml` (add a blank line, then remove it). Touching a file without changing its content does not reload once a version has loaded.
- `qs ipc call` can print "Target not found" and still exit 0. Check the output, not the exit code.
