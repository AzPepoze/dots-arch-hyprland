---
name: xmake
description: Facts and tricks for the xmake build tool (C/C++ builds, xmake.lua). Use when building, rebuilding, profiling build times, or debugging builds with xmake.
---

# xmake

Proven facts about xmake, one per bullet, each with its source.

## Profiling

- Per-file compile and link times: run the build with `XMAKE_PROFILE=perf:process`.
  - Example: `XMAKE_PROFILE=perf:process xmake -r` (full rebuild, so every file is timed).
  - Other modes: `perf:call` (times function calls), `trace`, `stuck`.
  - The docs don't state the time unit; report raw numbers.
  - Source: https://xmake.io/guide/extras/environment-variables.html
  - It prints one line per distinct command, sorted by total time, and drops every command under 1% of the total.
    - So a build of many similar files can print almost nothing.
    - Source: `core/base/os.lua` in the xmake install (`_is_profiling_process_perf`, `_run_exit_cbs`), v3.1.3.
- Cache hits hide compiles: with the build cache on (default `--ccache=y`), `-r` lists only the link.
  - For true compile times: `xmake f --ccache=n`, then delete `build/` and `bin/` before the timed build.
  - Seen on xmake v3.1.3.

## Build cache

- xmake has a built-in compile cache since v2.6.6; `ccache = true` needs no ccache program.
  - Off: `xmake f --ccache=n` or `set_policy("build.ccache", false)`.
  - Source: https://xmake.io/api/description/builtin-policies.html

## Flags and toolchains

- A flag that fails xmake's compiler check is dropped with the warning `add_ldflags("...") is ignored`.
  - Keep it with `{force = true}`, e.g. `add_ldflags("-Wl,--thinlto-cache-dir=...", {force = true})`.
  - Seen with `-Wl,--thinlto-cache-dir` on xmake v3.1.3.
- `set_toolchains("clang")` archives with `llvm-ar` when it is installed (needed for LTO static libraries).
  - Source: `toolchains/clang/xmake.lua` in the xmake install, v3.1.3.

## Running

- xmake refuses to run as root (e.g. in a CI container) unless `XMAKE_ROOT=y` is set.
  - Source: https://xmake.io/guide/extras/environment-variables.html
- `xmake test` builds targets that have `add_tests` even when they have `set_default(false)`; a plain `xmake` skips them.
  - Source: https://xmake.io/guide/basic-commands/run-tests.html

## Qt

- `import("detect.sdks.find_qt")`, then `find_qt(<qt dir>)`, returns the dirs Qt reports: `sdkdir`, `bindir`, `bindir_host`, `libexecdir`, `libexecdir_host`, `sdkver`.
  - moc can be in `bindir` or `libexecdir` (Debian and Ubuntu use libexec), so look in all four dirs, not a fixed path.
  - `find_qt(nil)` uses the `qmake` in PATH, which can be Qt 5.
  - Run on xmake v3.1.3.
- The `qt.qml` rule runs qmlcachegen with `--only-bytecode` when the target sets `add_values("qt.qml.only_bytecode", true)`. Without it, each QML file becomes a large C++ file.
  - Source: `rules/qt/qml/cachegen.lua` in the xmake install, v3.1.3.
- The qmlcachegen `.cpp` output is added as normal target files, so target flags (and a precompiled header) apply to it.
  - Source: `rules/qt/qml/prepare_qml.lua` in the xmake install, v3.1.3.

## Policies

- `xmake f --policies=<name>:n` did not override `set_policy(<name>, true)` set on a target in xmake.lua.
  - Seen with `build.optimization.lto` on xmake v3.1.3; to change it, edit the target's `set_policy`.
