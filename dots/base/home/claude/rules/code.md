# Code rules

Read before writing, reviewing or speccing code.

- **Reuse first:** one shared helper, never a second copy. Build reusable code or UI shared and generic from the start.
- **Dark mode:** neutral grays only (Tailwind `neutral-*`), no blue tint (`gray`, `slate`, `zinc`). Every surface gets a dark pair.
- **Dynamic by default:** behaviour from config, data and parameters. No magic numbers or copy-paste branches.
- **App prompts are generic:** prompts the product sends to its AI (not agent specs) state general rules that cover every case. Never copy a test case, a bug report's words or one scene into them; examples must differ from what you test with. Try a fix on new wording before calling it done; a fix that only works on the tested words is overfitting.
- **Long-term design:** pick what stays clean as the project grows. A quick one-off seems wanted? Ask first.
- **Readable first:** a newcomer follows any file top to bottom without jumping around. Readability beats cleverness and brevity.
  - Each function does one thing, fits on one screen, and is named for what it does (`cycleFaces`, `stopOnCtrlC`).
  - One word per idea across files, classes, functions and variables. Paired flows use one mirrored pair everywhere (`attach`/`detach`, not `attach` + `Opener`/`Closer`). Explanations use the code's words.
  - Entry code (`main()` or the exported function) sits at the end and reads like a list of steps.
  - One idea per line: name intermediate values; no nested ternaries, inline IIFEs, chained `??`/`?.` tricks or long inline expressions.
  - No top-level loose statements in scripts; wrap them in functions.
  - Constants and types live by who uses them: one file → top of that file; a few files in one feature → a constants or types file in that feature's folder; several features → the shared constants or types file. Fixed words that prompts, the AI, docs or logs must match exactly (protocol words, labels, message formats) always go in the shared constants file.
  - One file per flow, read top to bottom. Don't split a file under ~300 lines unless an unrelated second user needs a part.
  - Refactor touched code for clarity without asking (`implement` agents: only what the spec lists).
- **Comments:** none, except a one-line non-obvious why, and section headers in files with 2+ groups:
  ```
  # ============================
  # Config
  # ============================
  ```
  Order, skipping empty ones: Config, Types, State, Helpers, Main logic (named by topic), Entry point. Title only. Imports get none.
- **Logging:** a logger, not print: level, timestamp, category, thread-safe. Color only on TTY stderr, honour NO_COLOR. Category color = FNV-1a hash to a pastel hue.
- **Performance:** measure first, report before/after. Hot path: no allocation, locks or logging.
- **Temp tools:** one-off/diagnostic scripts live in a scratch dir outside the repo, deleted when done. If one must live in-repo briefly, remove it before finishing; rewriting it out of unpushed commits is the main agent's job. `utils/` is for lasting tools only.
- **Timing:** every tool, script, harness, sweep and long diagnostic prints wall time (total + slowest cases) and records per-run durations. A slow harness is a bug: parallelize, drop repeat work, re-time. Long diagnostics: explicit timeout, cheapest proof first. A repeated diagnostic becomes a timed harness.
- **Docs:** every code change updates its docs in the same change.
- **Symlink, don't copy:** config that needs no per-machine edit is linked to its source.
