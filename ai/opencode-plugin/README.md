# claudecode-opencode-plugin

A Claude Code plugin for delegating coding tasks to [OpenCode](https://opencode.ai) workers.

- **Skill `opencode-workers`**: how Claude starts, watches, stops, resumes and reviews workers with the `opencode-workers` tool.
- **`opencode-workers`**: runs each build with `opencode run` in its own git worktree, tracked and stoppable. `opencode-workers gather` finds facts in the repo itself, with the edit tools off.
- **Workers pane**: a live pane beside the chat. It shows the running workers of the session's repo and of the repos below the session's folder. Each card shows the worker's model, effort, state, tool counts, diff size, speed (tok/s, time to first token, tokens, cost), a think/tool/wait time bar and the last log line. A worker with no output for 60 s is marked stuck (orange); at 300 s (red) it gets a stop button. Stop asks for confirmation: press `s` or the button, then `y` or `n`. The detail view (open a card) shows the full log, colored by tool; press `f` to filter to read, edit or shell lines. Open the pane with `/opencode`.

## Quick start (Linux)

```sh
git clone <this repo> ~/Project/claudecode-opencode-plugin
ln -s ~/Project/claudecode-opencode-plugin ~/.claude/skills/opencode
ln -s "$PWD/skills/opencode-workers/opencode-workers" ~/.local/bin/opencode-workers
```

Needs `opencode` on PATH and a git repository to run workers in. Worker reports and the token, cost and tool stats also need `sqlite3`.

## Windows

The same files run under Git Bash, where `/tmp` is your Temp folder. Install them with the **Sync AI Setup** menu entry of [dots-windows](https://github.com/AzPepoze/dots-windows), which also adds the `opencode-workers` command and `sqlite3`.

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

## More

| Topic | File |
|---|---|
| How Claude uses the workers | [skills/opencode-workers/SKILL.md](skills/opencode-workers/SKILL.md) |
| Rules every worker gets | [skills/opencode-workers/common.md](skills/opencode-workers/common.md) |
| Rules per kind of work | `~/.claude/agents/implement.md` and `gather.md`, the same ones the Claude agents use |
| Per-repo worker rules | put them in `<repo>/.agent-rules.md` |
