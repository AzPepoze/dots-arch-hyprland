---
name: docs-rules
description: Rules for README files, docs pages, help text and install guides that end users or new contributors read. Use before writing, editing or reviewing any of them.
---

# Docs rules

Read before writing or editing docs for end users: README, `docs/`, help text, install guides. Dev docs (`docs/contributing.md`, `docs/dev/`) follow it too: their reader is new to the repo. Replies to the user: `~/.claude/output-styles/my-replies.md`.

The reader knows nothing about the project or its tools. Comfort first: they copy, paste, and it works.

## Words

- Plain words; explain every term the first time, or don't use it.
- **Kind wording:** no heading or sentence makes the reader feel stupid (never "Stuck?").
- Short sentences. Diagrams, tables and short bullets over paragraphs (flowcharts go top to bottom, `flowchart TB`, unless 4 nodes or fewer).
- Commands and code: own fenced block (never in a table or a sentence).
- Copy-paste safe: no `$` prompt; placeholders like `<output>` explained right under the block.

## Flow

- **Guide shape:** every page or section that teaches how to do something has, in this order:
  1. **Name:** what the reader will get done.
  2. **Summary:** what it is and what we will do, described in 1-3 sentences, never as steps. Then what they need before step 1.
  3. **Numbered steps**, each with: a short bold title, the command or action, then what it does in plain words.
     - 2+ actions in a step: numbered sub-steps, one action each, never joined in a sentence. The explanation comes once, after the last one.
- **Every instruction follows the steps rule:** a note, alert or bullet that asks for 2+ actions becomes numbered steps, one action each. Never "select X, open Y and click Z" in one line.
  - This includes old text you move or reword: bring it up to these rules in the same edit.
- **Real path first:** the steps a real user takes, in the order they take them.
  - Real UI names in bold, checked in the code.
- **Check it worked:** when the result is not obvious, the step says how to check it (the expected output).
- **Page order:** main steps, optional steps, "Common problems", links to other pages. Skip the parts a page doesn't have.
- **No jumping:** no "go back to step N", no jump to another page mid-flow.
  - Exception: a download named in a step ("the latest release") is linked right there.
- **Shortcuts are dev-only:** tool shortcuts (e.g. a build tool's `run`) only in dev docs, labelled as a shortcut.
- **Common problems part:** setup pages end with a "Common problems" section: common errors and what to do.
- **One way when one works:** a command that covers every platform beats per-platform alternatives.
  - Exception: package stores (README, "Every place to get it").

## Command usage

Only for our own programs that have a command line:

- **Usage line:** a `bash` block with the program, its arguments and options: `<program> [wallpaper] [options]`.
- **Options table** right below it: Option (short and long form, `-o --output`) | Default | Description. List every option, checked in the code.
- It goes in the README. Really large: its own page, linked from the README.

## Variants and coverage

- **One flow, one page:** steps shared by every variant (platform, distro, desktop) appear once.
  - The part that differs folds open inside its step: `<details>`, blank line after `<summary>`, code blocks not indented inside lists.
  - No `<details>` in the renderer: one sub-heading per variant instead.
  - GitHub shows an alert (`> [!TIP]`) inside `<details>` as plain `[!TIP]` text: put the alert outside the block, or a plain quote inside. Checked with `gh api markdown -f mode=gfm -f text=...`.
  - Example: install is one page; only "install libraries" differs per distro.
- **Cover every case:** each platform the project supports gets exact copy-paste commands, then an "Other" part using upstream library names.
  - A reader stuck on a step means that step lacks exact commands.
- **Tested means run:** a command counts as tested on a platform only when it was run there (by an agent or the user).
  - Agents run them in a throwaway container or VM, or read-only ones on the host.
  - Mark "tested" / "not tested" only on parts that really differ per platform; shared steps get no label.

## Layout

- **Folders:** 6+ doc pages → group them in topic folders.
  - Moving a page updates every link and every path to it in code.
- **File names:** lowercase with dashes (`install-linux.md`).
  - Pages with a clear reading order may start with a number (`01-install-linux.md`).
- **No index page** in `docs/` or its folders: the README "More" table is the only list of pages.

## README

- For users who download the release.
- Contents: what it is, needs, install, start, use (with "Command usage") and change it, help, then a "More" table of one-topic pages that link back.
  - Help holds common problems first, then where to ask or report a bug.
- **Every place to get it:** the install section shows each place the project is published (releases page, AUR, other package stores), with its link and exact command.
  - A distro's own store comes before the install script, under its own heading.
- No clone flags, dev tools or build steps. No dev history.
- If there is no release (users must build): the full build steps go in the install docs.
  - The README may hold one short quick start: get the source, run the install script, run the program.
- Dev setup, run-from-source, build, tests and layout go in the dev docs (`docs/contributing.md` or a `docs/dev/` folder).
- The repo instructions file covers how to work on the repo only.
