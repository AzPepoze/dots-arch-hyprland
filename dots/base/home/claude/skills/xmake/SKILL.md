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
- On CI the build cache is off unless `XMAKE_ACTION_BUILD_CACHE` is set. A command that starts a clean environment (`runuser ... env`) drops it, so pass it again.
  - Source: `modules/private/cache/build_cache.lua` in the v3.1.3 install; setting it cut a warm CI build from 178 s to 31 s.

## Flags and toolchains

- A flag that fails xmake's compiler check is dropped with the warning `add_ldflags("...") is ignored`.
  - Keep it with `{force = true}`, e.g. `add_ldflags("-Wl,--thinlto-cache-dir=...", {force = true})`.
  - Seen with `-Wl,--thinlto-cache-dir` on xmake v3.1.3.
- `set_toolchains("clang")` archives with `llvm-ar` when it is installed (needed for LTO static libraries).
  - Source: `toolchains/clang/xmake.lua` in the xmake install, v3.1.3.

## Running

- xmake refuses to run as root (e.g. in a CI container) unless `XMAKE_ROOT=y` is set.
  - Source: https://xmake.io/guide/extras/environment-variables.html
- In a git worktree inside the main repo, `cd` into it and also pass `-P .`. Without `-P`, xmake can use the outer project; with `-P <path>` from elsewhere, output lands in the current folder. Seen on v3.1.3.
- `xmake test` builds targets that have `add_tests` even when they have `set_default(false)`; a plain `xmake` skips them.
  - Source: https://xmake.io/guide/basic-commands/run-tests.html
- In xmake v3.0.7 (Ubuntu 26.04 package), `xmake show -l targets` knows only `--json`; `--format=json` came later. `--json` still works in v3.1.3.
  - Source: `xmake/plugins/show/xmake.lua` at tag v3.0.7 vs the v3.1.3 install.
- In xmake v3.0.7, `xmake install` takes one target per call (`xmake install [options] [target]`); extra target names fail with `invalid argument`.
  - Source: `xmake/actions/install/xmake.lua` at tag v3.0.7, and a CI failure.

## Qt

- `import("detect.sdks.find_qt")`, then `find_qt(<qt dir>)`, returns the dirs Qt reports: `sdkdir`, `bindir`, `bindir_host`, `libexecdir`, `libexecdir_host`, `sdkver`.
  - moc can be in `bindir` or `libexecdir` (Debian and Ubuntu use libexec), so look in all four dirs, not a fixed path.
  - `find_qt(nil)` uses the `qmake` in PATH, which can be Qt 5.
  - Run on xmake v3.1.3.
- The `qt.qml` rule runs qmlcachegen with `--only-bytecode` when the target sets `add_values("qt.qml.only_bytecode", true)`. Without it, each QML file becomes a large C++ file.
  - Source: `rules/qt/qml/cachegen.lua` in the xmake install, v3.1.3.
- The qmlcachegen `.cpp` output is added as normal target files, so target flags (and a precompiled header) apply to it.
  - Source: `rules/qt/qml/prepare_qml.lua` in the xmake install, v3.1.3.

## System libraries

- `find_program` caches "not found" too. After installing the program, only `xmake f -c` or `{force = true}` finds it.
  - Seen on xmake v3.1.3.
- `add_packages("pkgconfig::x")` can drop the include dir when the headers sit outside `/usr/include` (openSUSE: `wayland-client`, `xkbcommon`). Read `pkg-config --cflags-only-I x` and add those dirs yourself.
  - Seen on opensuse/tumbleweed CI, xmake v3.1.3.
- A target inside `if has_config("x")` does not exist when the option is off. `xmake build` then passes, but `xmake install <target>` fails with `is not a valid target name`.
  - Seen in an Arch package build, xmake v3.1.3.

## Policies

- `xmake f --policies=<name>:n` did not override `set_policy(<name>, true)` set on a target in xmake.lua.
  - Seen with `build.optimization.lto` on xmake v3.1.3; to change it, edit the target's `set_policy`.
- The package license check warns when a target links a static LGPL package unless the target itself is LGPL, even for a GPL target. `set_policy("check.target_package_licenses", false)` on the target turns it off.
  - Source: `modules/core/base/license.lua` (`compatible()`) and `core/project/policy.lua` in the v3.1.3 install.

## Packages

- A local `package("x") set_base("ffmpeg")` reuses the base package's urls, versions and `on_install`, and its own `add_configs` reach the base install loop. It does not carry the base package's description-scope `add_deps` (nasm was not installed), so declare them again.
  - Seen on xmake v3.1.3 with the xmake-repo ffmpeg package.
- The xmake-repo `ffmpeg` package turns each declared config into `--enable-<name>`/`--disable-<name>` and always passes `--enable-version3`; it has no `vulkan` config.
  - Source: `packages/f/ffmpeg/xmake.lua` in xmake-repo (on_install config loop).
- A static ffmpeg built with `vaapi = true` needs `va-drm`, `va-x11`, `va`, `drm` and `X11` syslinks; the package adds only `dl` and `pthread`, so its install-time link test fails with undefined `vaErrorStr`, `vaGetDisplay`, `XOpenDisplay`.
  - Seen on Ubuntu 26.04 CI with xmake-repo ffmpeg 7.1.
- `add_packages("pkgconfig::libavcodec")` gives a target the include dirs and links from the system `.pc` file (Fedora keeps FFmpeg headers in `/usr/include/ffmpeg`).
  - Seen on fedora:latest CI.

## Tasks

- A task's `set_menu` gets xmake's common options (including `-y/--yes`) only when it has an `options` table; then `option.get("yes")` reads the built-in flag. Declaring an own `yes` option warns "option name 'yes' is a built-in name".
  - Source: `core/base/task.lua` (lines ~172-185) and `core/base/option.lua` (~344) in the v3.1.3 install.
- In a task script, `import`, `io` and `try` work inside the `on_run` closure, not in file-level functions. Put helpers in a module and `import` it from `on_run`.
  - Seen on xmake v3.1.3.
