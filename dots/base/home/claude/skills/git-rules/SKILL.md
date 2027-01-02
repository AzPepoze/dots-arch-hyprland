---
name: git-rules
description: Rules for commits, hooks, pushes, branches and pull requests. Use before committing, pushing, merging, branching, opening a PR or setting up Husky.
---

# Git rules

"I" and "me" are the user; "you" is the main agent.

## Commit

- Commit each finished logical change without asking. Still trying things on the same file? Wait for my OK, or commit a safe point before a risky step.
- `type(scope): lowercase summary`, no period, under 72 characters, `!` for breaking.
- Stage explicit paths, never `git add -A`. Scan the diff for personal data.
- Look with one `git-look`, not separate status, log and diff calls. Don't read a diff again that hasn't changed.
- Fixes a GitHub issue: end with `Fixes #N`, one per line. Check that it exists and is open.

## Hooks

- The repo's hooks run on every commit of finished work. Not active? Install them the repo's way. One fails? Fix the cause.
- Unfinished work: put `[skip ci]` in the message, plus `--no-verify` when the hooks don't read it.
- Setting up a repo with a `package.json`: add Husky with the checks in `commit-msg`, which exits 0 on `[skip ci]`. No `pre-push` hook, no auto-fix.

## Push

Only when I say so in this task. Two exceptions:
- **Prompt files** (`CLAUDE.md`, `agents/`, `skills/`, `output-styles/`): commit and push after every edit. Their home and steps: `editing-prompts` skill.
- **An upstream sync in the dots repo:** push once its checks pass.

Fetch and check the status again right before a push. Never sync on your own.

**CI and deploys:** one `gather` per run watches it to the end, never you. Start it right after the push or merge, and do other work meanwhile.
- Its spec: the repo, the commit or PR, and what to report: the result of each job, and for a failed one the error lines and the run link.
- It only watches. Merging, re-running and fixing stay with you.

## Branches and PRs

- No new branch unless I ask. Worktree branches merge back and are deleted.
- A PR has a summary, the main changes, and what was checked.
