---
name: github-issues
description: Rules for creating, updating, splitting and reading GitHub issues with gh, and for censoring and attaching images. Use before creating, editing or commenting on an issue, or acting on one, including when the user says "create issue" or "make an issue about" something.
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
- **Vague ask → still create the issue**, in my words. I may want to think about it later.
  - Don't ask me to settle the details, before or after, and don't list them under Needs you. This beats "Unclear? Ask" in `CLAUDE.md`.
  - Ask only when you can't tell what the issue is about or which repo it belongs to.
  - The details get decided when I ask to start work on the issue.

## Images

- I sent an image for the issue → attach it, without asking, once it is censored.
- Tool: `~/.claude/skills/github-issues/censor_image.py`.

1. Open the image and look for private things: names, emails, home paths, account IDs, tokens, IPs, private chats or docs, faces, other windows.
   - Real data an app shows counts as private too, even with no person in it: record names, addresses, dates, stock, item codes, table rows.
   - So does the picture inside a video or photo on the page.
   - Keep visible: labels, buttons, error text, player controls and my drawn marks.
2. `censor_image.py scan <input>` lists the text it can read as `X,Y,W,H`, a `PRIVATE` mark and the word.
   - It misses text and marks harmless words: my own look decides.
3. `censor_image.py cover <input> <output.png> --box X,Y,W,H` (repeat `--box`), output in the scratchpad.
   - Run it with no box when nothing is private: it still drops the metadata.
   - It draws solid blocks. Never blur or pixelate: that can be undone.
4. Open the output: everything private is covered, and the problem still shows.
   - Can't cover it without hiding the problem, or not sure it is private? Ask before uploading.
5. Attach the output, never the original:
   - `gh issue create|edit|comment ... --attach '<output.png>#<alt text>'` (proven on `edit`, gh 2.108.0).
   - `![alt](./<output.png>)` in the body places it; without that it goes at the end.
   - Alt text and file name hold no private data either.
6. Read the issue back: the body has a `github.com/user-attachments` link.

- Describe only what the image clearly shows; half-hidden text is not guessed.

## Closing

- Never close by hand: `Fixes #N` in the commit closes it on merge to `main`.

## Report

- List each issue: number, title, created or updated.
- Image attached: say what was covered, or that nothing was private.
