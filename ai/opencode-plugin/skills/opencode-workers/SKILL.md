---
name: opencode-workers
description: Run gather and build jobs on cheap OpenCode models (DeepSeek, Ember, Savant or any `opencode models` id) with the `opencode-workers` tool. Use before starting a gather or implement job, or when the user says opencode, ds, deepseek, ember or subq.
---

# opencode-workers

Which job goes to a worker, and how to check it: the `delegating` skill. All commands and settings: run `opencode-workers` without arguments.

## Models

| Alias | Use for |
|---|---|
| `ember` | Facts, small and easy edits |
| `ds` | Builds |
| `subq-go` | Backup for `ds` |

- Always level `low`: higher ones cost more and passed no more often.
- Don't ask which model to use. One the user names wins: `pro` (DeepSeek V4 Pro) or any id from `opencode models`.

## Commands

```
opencode-workers gather <name> <prompt-file>        facts, in the repo itself, edit tools off
opencode-workers run <name> ds <prompt-file> low    build, in .worktrees/<name> on branch <name>
opencode-workers resume <name> "<text>"             answer its question, ask more, or correct it
opencode-workers status | peek | result | diff | stop | drop <name>
```

- Start `gather` and `run` with `run_in_background: true`: they wait, then print the report.
- After a `resume`, start `opencode-workers wait <name>` in the background, or nothing tells you it finished.
- The prompt file holds only the spec. The worker already gets the rules of our `gather` or `implement` agent and the repo's `.agent-rules.md`.
- A build starts from the last commit: uncommitted changes are not in it.
- The report starts with `QUESTION:`? Nothing was built yet.
- "Verified" in a report counts for nothing: read the diff and run the check in the worktree.
- Landing: commit in the worktree, `git cherry-pick <name>`, then `drop <name>`.

## Gotchas

- "running" in `status` without a process means the session crashed. The worktree survives: `resume` it.
- `done rc=127` right after the start: `opencode` was not found.
- `/tmp` is small: after many workers, check `df -h /tmp`.
