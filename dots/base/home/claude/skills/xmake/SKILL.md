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
- Cache hits hide compiles: with the build cache on (default `--ccache=y`), `-r` lists only the link.
  - For true compile times: `xmake f --ccache=n`, then delete `build/` and `bin/` before the timed build.
  - Seen on xmake v3.1.3 (linux-wallpaperengine, 2026-12-20).

## Build cache

- xmake has a built-in compile cache since v2.6.6; `ccache = true` needs no ccache program.
  - Off: `xmake f --ccache=n` or `set_policy("build.ccache", false)`.
  - Source: https://xmake.io/api/description/builtin-policies.html

## Policies

- `xmake f --policies=<name>:n` did not override `set_policy(<name>, true)` set on a target in xmake.lua.
  - Seen with `build.optimization.lto` on xmake v3.1.3; to change it, edit the target's `set_policy`.
