---
name: opencode-workers
description: Delegate coding tasks to OpenCode models (DeepSeek V4.1 Flash, DeepSeek V4 Pro, Muse Ember 1.1, SubQ Savant 1.5, or any `opencode models` id) with full control through the `opencode-workers` tool: start, peek, wait, stop, resume, diff, result. Use when the user says opencode/ds/deepseek/ember/subq, or wants implementation delegated cheaply while Claude reviews and tests.
---

# opencode-workers

Tool: `opencode-workers` (on PATH, works in any git repo; run `opencode-workers` with no args for usage). Every worker runs `opencode run --auto` in its own git worktree. Treat all workers as overconfident: never trust "verified" without running it yourself.

## Models

| Alias | OpenCode id | Effort variants | Use for |
|---|---|---|---|
| `ds` (default) | `opencode-go/deepseek-v4.1-flash` | yes (`#low`..`#max`) | normal implementation |
| `pro` | `opencode-go/deepseek-v4-pro` | yes | hard work: concurrency, protocols, security, big refactors |
| `ember` | `opencode/muse-ember-1.1-free` | yes (`#low`..`#max`) | free (OpenCode Zen) |
| `subq-go` | `opencode-go/subq-savant-1.5` | no | second choice, mechanical edits |

Any full id from `opencode models` also works as the model argument. Effort shows as `<model>/<effort>` in `status`, `result` and `stats`; a model with no variants shows `none` and `start` warns if you passed one. Override `ds` with `OPENCODE_WORKERS_DS_MODEL`.

## Workflow
0. **Ask which model to use** before the first worker of a task (AskUserQuestion; `ds` recommended, listed first). Use the answer for the whole task; ask again for a new task. If the owner already picked one, don't re-ask; choose the effort yourself: `max` for hard work, `high` for normal implementation, `low`/`medium` for mechanical edits.
1. Write a prompt file: goal, exact files, constraints, and a mechanical check (build/test command). Small, explicit tasks. Generic rules come from `common.md`; per-repo rules go in `<repo>/.agent-rules.md` (appended automatically).
2. **Launch with `opencode-workers run <name> <model> <prompt-file> [low|medium|high|max] [timeout]` and `run_in_background: true`.** It starts, waits, then prints status and report, so the harness notifies you on finish. A bare `opencode-workers start` gives NO notification. Each task gets worktree `<repo>/.worktrees/<name>` (override with `OPENCODE_WORKERS_WT_DIR`; added to `.git/info/exclude`) on branch `<name>`, seeded with a copy of the repo's `build/` and `.xmake/` (`OPENCODE_WORKERS_SEED_DIRS`); a repo with no commits runs in place (one task at a time then). Independent tasks on different files can run in parallel.
3. Watch with `opencode-workers status`, `opencode-workers peek <name>`. A resumed task (`opencode-workers resume`) needs its own `opencode-workers wait <name>` in the background to notify. If a task wanders: `opencode-workers stop`, then `opencode-workers resume <name> "narrower instruction"`.
4. The report starts with `QUESTION:`? Nothing was built yet. Answer with `opencode-workers resume <name> "<answers>"`; a choice that is the user's goes to the user first.
5. Review: `opencode-workers result <name>`, `opencode-workers diff <name>`, read the changed files, build and test yourself in the worktree.
6. Land: commit in the worktree (Conventional Commits) and `git cherry-pick <name>`; only commit/push when the user asked. Then `opencode-workers drop <name>` (logs the run for `opencode-workers stats`).

## Benchmark (2026-12-08, 3 small agent tasks x 2 runs each)
Tasks: fix 2 bugs to pass a check, rename a function across 3 files and run a check, read-only lookup answered as one `path:line`.

| Model | Pass | Avg time | Followed output format |
|---|---|---|---|
| ds (go) | 6/6 | 12 s | yes |
| subq-go (Savant 1.4) | 6/6 | 12 s | yes |

All passed: the tasks were too easy to rank on skill. `ds` stays default because it has effort variants and a Pro sibling. Run `opencode-workers stats` for real-task history.

## Gotchas
- Never launch a worker with a bare `&`; always use `opencode-workers` so it is tracked and stoppable. Check `opencode-workers status` before starting a task that touches the same files.
- `opencode-workers resume` uses `opencode run -c` (continue the last session in that worktree) with the model the task started with.
- On Linux `/tmp` is a small tmpfs: after a big batch run `df -h /tmp` and delete stale worker copies (see `common.md`).
- Session crashes kill workers; worktrees survive. After a restart check `opencode-workers status` (stale "running" with no process) and commit/resume. Commit worktree progress to `<name>` before leaving, since /tmp may be cleared.
- `done rc=127` right after a start: the worker process never started. Check that `opencode` runs in bash.
- Windows: runs under Git Bash. `/tmp` is the user's Temp folder, and token, cost and tool stats need `sqlite3` on PATH (they show `-` without it).
