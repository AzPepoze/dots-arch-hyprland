---
name: code-rules
description: Rules for code design, readability, comments, logging, timing, temp tools and env files. Use before writing, reviewing or speccing code in any language.
---

# Code rules

Read before writing, reviewing or speccing code.

## Design

- **Reuse first:** one shared helper, never a second copy.
  - Build reusable code or UI shared and generic from the start.
- **Dynamic by default:** behaviour from config, data and parameters.
  - No magic numbers or copy-paste branches.
- **Long-term design:** code style, project structure and implementation stay easy to maintain as the project grows.
  - A quick one-off seems wanted? Ask first.
- **Built for the second case:** data and code for the first program, customer or device get a shape that the next one can use without a copy.
- **Dark mode:** neutral grays only (Tailwind `neutral-*`), no blue tint (`gray`, `slate`, `zinc`).
  - Every surface gets a dark pair.
- **App prompts are generic:** prompts the product sends to its AI (not agent specs) state general rules that cover every case.
  - Never copy a test case, a bug report's words or one scene into them.
  - Examples must differ from what you test with.
  - Try a fix on new wording before calling it done; a fix that only works on the tested words is overfitting.

## Readable first

A newcomer follows any file top to bottom without jumping around. Readability beats cleverness and brevity.

- Each function does one thing, fits on one screen, and is named for what it does (`cycleFaces`, `stopOnCtrlC`).
- One word per idea across files, classes, functions and variables.
  - Paired flows use one mirrored pair everywhere (`attach`/`detach`, not `attach` + `Opener`/`Closer`).
  - Explanations use the code's words.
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
- Touched code needs a refactor for clarity? Suggest it and wait for my yes (`implement` agents: only what the spec lists).

## Comments

- No comments, except a one-line non-obvious why.
- Section headers are allowed in files with 2+ groups:
  ```
  # ============================
  # Config
  # ============================
  ```
- Header order, skipping empty ones: Config, Types, State, Helpers, Main logic (named by topic), Entry point.
- Section headers hold the title only.
- Imports get no header.

## Running code

- **Logging:** a logger, not print: level, timestamp, category, thread-safe.
  - Color only on TTY stderr; honour NO_COLOR.
  - Category color = FNV-1a hash to a pastel hue.
- **Performance:** measure first, report before/after.
  - Hot path: no allocation, locks or logging.
- **Timing:** every tool, script, harness, sweep and long diagnostic prints wall time (total + slowest cases) and records per-run durations.
  - A slow harness is a bug: parallelize, drop repeat work, re-time.
  - Long diagnostics: explicit timeout, cheapest proof first.
  - A repeated diagnostic becomes a timed harness.
- **Temp tools:** one-off/diagnostic scripts live in a scratch dir outside the repo, deleted when done.
  - If one must live in-repo briefly, remove it before finishing.
  - Rewriting an in-repo temp script out of unpushed commits is the main agent's job.
  - `utils/` is for lasting tools only.

## Repo hygiene

- **Docs:** every code change updates its docs in the same change, new options and extension points included.
- **Symlink, don't copy:** config that needs no per-machine edit is linked to its source.
- **Env example files** (`.env.example`):
  - Group keys by topic under section headers; sort the keys inside a group.
  - No header comment at the top of the file (no "copy to .env" note): the file starts with the first section.
  - In each group the main keys come first, then a blank line, then that group's optional keys, commented out. Never one optional block at the end of the file.
  - Each key line ends with a `#` comment saying what the key accepts (`# nvr | cam`, `# seconds`).
  - Check first that the loader ignores inline comments; if it does not, fix the loader.
