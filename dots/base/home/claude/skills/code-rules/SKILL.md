---
name: code-rules
description: Rules for code design, readability, comments, logging, timing, temp tools and env files. Use before writing, reviewing or speccing code in any language.
---

# Code rules

## Design

- **Reuse first:** one shared helper, never a second copy.
- **Fix the cause where it lives:** the change goes in the function or file that already owns that job, or in a new, well-named function. Never an extra `if` for the one reported case, and never the same fix scattered over several callers.
  - A growing if/else chain becomes a table, a map or separate functions.
- **Dynamic by default:** behaviour from config, data and parameters.
  - No magic numbers or copy-paste branches.
- **Built for the second case:** data and code for the first program, customer or device get a shape that the next one can use without a copy.

## Readable first

A newcomer follows any file top to bottom without jumping around.

- Each function does one thing, fits on one screen, and is named for what it does (`cycleFaces`, `stopOnCtrlC`).
- One word per idea across files, classes, functions and variables.
  - Paired flows use one mirrored pair everywhere (`attach`/`detach`, not `attach` + `Opener`/`Closer`).
- Entry code (`main()` or the exported function) sits at the end and reads like a list of steps.
- One idea per line: name intermediate values.
  - No nested ternaries, inline IIFEs, chained `??`/`?.` tricks or long inline expressions.
- No top-level loose statements in scripts; wrap them in functions.
- Constants and types live by who uses them:
  - One file → top of that file.
  - A few files in one feature → a constants or types file in that feature's folder.
  - Several features → the shared constants or types file.
- Exception: fixed words that prompts, the AI, docs or logs must match exactly (protocol words, labels, message formats) always go in the shared constants file.
- One file per flow, read top to bottom.
  - Don't split a file under ~300 lines unless an unrelated second user needs a part.
- Touched code needs a refactor for clarity? Suggest it and wait for my yes (agents: only what the spec lists).

## Comments

- No comments, except a one-line non-obvious why.
- Section headers are allowed in files with 2+ groups:
  ```
  # ============================
  # Config
  # ============================
  ```
- Header order, skipping empty ones: Config, Types, State, Helpers, Main logic (named by topic), Entry point.
- Imports get no header.

## Running code

- **Performance:** measure first, report before/after.
  - Hot path: no allocation, locks or logging.
- **Timing:** every tool, script, harness, sweep and long diagnostic prints wall time (total + slowest cases) and records per-run durations.
- **Temp tools:** one-off/diagnostic scripts live in a scratch dir outside the repo, deleted when done.
  - `utils/` is for lasting tools only.

## Repo hygiene

- **Docs:** every code change updates its docs in the same change, new options and extension points included.
- **Symlink, don't copy:** config that needs no per-machine edit is linked to its source.

## Only when it applies

Logging, dark mode, prompts inside a product, or a `.env.example`: read `special-cases.md` in this folder.
