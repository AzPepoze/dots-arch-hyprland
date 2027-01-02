---
name: opencode-workers
description: Delegate coding tasks to OpenCode models (DeepSeek V4.1 Flash, DeepSeek V4 Pro, Muse Ember 1.1, SubQ Savant 1.5, or any `opencode models` id) with full control through the `opencode-workers` tool: start, peek, wait, stop, resume, diff, result. Use when the user says opencode/ds/deepseek/ember/subq, or wants implementation delegated cheaply while Claude reviews and tests.
---

# opencode-workers

Tool: `opencode-workers` (on PATH, works in any git repo; run `opencode-workers` with no args for usage). A build worker runs `opencode run --auto` in its own git worktree. Treat all workers as overconfident: never trust "verified" without running it yourself.

## Models

| Alias | OpenCode id | Use for |
|---|---|---|
| `ds` | `opencode-go/deepseek-v4.1-flash` | builds |
| `ember` | `opencode-go/muse-ember-1.1` | gathering facts, small and easy edits |
| `subq-go` | `opencode-go/subq-savant-1.5` | backup for `ds` |
| `pro` | `opencode-go/deepseek-v4-pro` | only when the user names it |

- Level: `low`. Higher levels cost more and passed no more often (see Benchmark).
- Any full id from `opencode models` also works, but without a level. Override `ds` with `OPENCODE_WORKERS_DS_MODEL`.
- Don't ask which model to use. The user names one: use that for the whole task.

## Gather facts

`opencode-workers gather <name> <prompt-file>` with `run_in_background: true`. It waits, then prints the report.

- Runs in the repo itself, so it sees uncommitted changes. Its edit tools are off; shell commands are limited only by its rules.
- Ask the same worker more with `opencode-workers resume <name> "<question>"`, then `wait <name>` and `result <name>`.

## Build
1. Write a prompt file: goal, exact files, constraints, and a mechanical check (build/test command). Small, explicit tasks. The worker already gets `common.md`, the rules of the Claude agent (`~/.claude/agents/implement.md`, or `gather.md`) and `<repo>/.agent-rules.md`, but not the global `CLAUDE.md`.
   - Its worktree starts at the last commit: uncommitted changes are not in it.
2. **Launch with `opencode-workers run <name> <model> <prompt-file> [low|medium|high|max] [timeout]` and `run_in_background: true`.** It starts, waits, then prints status and report, so the harness notifies you on finish. A bare `opencode-workers start` gives NO notification. Each task gets worktree `<repo>/.worktrees/<name>` (override with `OPENCODE_WORKERS_WT_DIR`; added to `.git/info/exclude`) on branch `<name>`, seeded with a copy of the repo's `build/` and `.xmake/` (`OPENCODE_WORKERS_SEED_DIRS`); a repo with no commits runs in place (one task at a time then). Independent tasks on different files can run in parallel.
3. Watch with `opencode-workers status`, `opencode-workers peek <name>`. A resumed task (`opencode-workers resume`) needs its own `opencode-workers wait <name>` in the background to notify. If a task wanders: `opencode-workers stop`, then `opencode-workers resume <name> "narrower instruction"`.
4. The report starts with `QUESTION:`? Nothing was built yet. Answer with `opencode-workers resume <name> "<answers>"`; a choice that is the user's goes to the user first.
5. Review: `opencode-workers result <name>`, `opencode-workers diff <name>`, read the changed files, build and test yourself in the worktree.
6. Land: commit in the worktree (Conventional Commits) and `git cherry-pick <name>`; only commit/push when the user asked. Then `opencode-workers drop <name>` (logs the run for `opencode-workers stats`).

## Benchmark (2027-01-02)

Real past jobs in a sandbox, 2 runs each: 2 search jobs, and 8 build jobs in C++, TypeScript, QML, Python and Lusia with a check script.

| Model | Level | Search | Build | Cost per build | Time per build |
|---|---|---|---|---|---|
| ds | low | 4/4 | 16/16 | $0.021 | 211 s |
| ds | high | 3/4 | 13/15 | $0.028 | 226 s |
| ember | low | 4/4 | 15/16 | $0.011 | 132 s |
| ember | high | 3/4 | 14/16 | $0.018 | 206 s |
| ember | max | 2/4 | 15/16 | $0.027 | 308 s |
| Haiku | medium | 3/4 | 14/16 | $0.193 | 245 s |
| Haiku | high | 4/4 | 12/12 | $0.385 | 343 s |

- Nearly all failed builds are one job, so this shows "good enough with a clear spec", not which model is smarter.
- Haiku `high` ran only 6 of the 8 build jobs.
- Not measured: how clean the code is. Read every diff for special cases, if/else piles and code in the wrong file.

## Gotchas
- Never launch a worker with a bare `&`; always use `opencode-workers` so it is tracked and stoppable. Check `opencode-workers status` before starting a task that touches the same files.
- `opencode-workers resume` uses `opencode run -c` (continue the last session in that worktree) with the model the task started with.
- On Linux `/tmp` is a small tmpfs: after a big batch run `df -h /tmp` and delete stale worker copies (see `common.md`).
- Session crashes kill workers; worktrees survive. After a restart check `opencode-workers status` (stale "running" with no process) and commit/resume. Commit worktree progress to `<name>` before leaving, since /tmp may be cleared.
- `done rc=127` right after a start: the worker process never started. Check that `opencode` runs in bash.
- Windows: runs under Git Bash. `/tmp` is the user's Temp folder, and token, cost and tool stats need `sqlite3` on PATH (they show `-` without it).
