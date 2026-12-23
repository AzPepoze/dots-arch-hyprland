---
name: github-issues
description: Rules for creating, updating, splitting and reading GitHub issues with gh. Use before creating, editing or commenting on an issue, or acting on one, including when the user says "create issue" or "make an issue about" something.
---

# GitHub issues

## Before writing

- Search open and closed issues first.
- An issue already covers the ask → update it (edit the body or comment), don't open a new one.
- Read every comment on an issue before acting on it or asking about it.
  - Mine say what is already decided, done or being tested.

## Split

- Unrelated asks in one request → one issue each, without asking.
- Related points (same feature or problem) stay in one issue.
- An existing issue covers only some of the asks → update it for those, open new ones for the rest.
- An existing issue mixes unrelated asks → keep one in it, move the others to their own issues.

## Writing

- Body: only what I said, reworded to be clear, plus facts from the code. No template padding.
- Log decisions.

## Closing

- Never close by hand: `Fixes #N` in the commit closes it on merge to `main`.

## Report

- List each issue: number, title, created or updated.
