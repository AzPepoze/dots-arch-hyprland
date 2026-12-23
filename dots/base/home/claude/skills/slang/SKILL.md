---
name: slang
description: Facts about the Slang shader compiler (slangc, libslang) compiling GLSL to SPIR-V. Use when a GLSL shader compiled with Slang draws something different from what its source says.
---

# Slang

Proven facts, one per bullet.

## GLSL input

- Writes to a fragment shader `in` variable are dropped without an error, so later reads still see the original value.
  - Proved: the same shader was right once the input was copied to a global at the start of `main` and the writes went to the copy.
  - Fix: rename the input, declare a global with the old name, and copy it as the first line of `main`.
