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
