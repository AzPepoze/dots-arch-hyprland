# claudecode-opencode-plugin

A Claude Code plugin for delegating coding tasks to [OpenCode](https://opencode.ai) workers.

- **Skill `opencode-workers`**: how Claude starts, watches, stops, resumes and reviews workers with the `opencode-workers` tool.
- **`opencode-workers`**: runs each task with `opencode run` in its own git worktree, tracked and stoppable.
- **Workers pane**: a live pane beside the chat. Each card shows the worker's model, effort, state, tool counts, diff size, speed (tok/s, time to first token, tokens, cost), a think/tool/wait time bar and the last log line. A worker with no output for 60 s is marked stuck (orange); at 300 s (red) it gets a stop button. Stop asks for confirmation: press `s` or the button, then `y` or `n`. The detail view (open a card) shows the full log, colored by tool; press `f` to filter to read, edit or shell lines. Open the pane with `/opencode`.

## Quick start

```sh
git clone <this repo> ~/Project/claudecode-opencode-plugin
ln -s ~/Project/claudecode-opencode-plugin ~/.claude/skills/opencode
ln -s "$PWD/skills/opencode-workers/opencode-workers" ~/.local/bin/opencode-workers
```

Needs `opencode` on PATH and a git repository to run workers in.

## More

| Topic | File |
|---|---|
| How Claude uses the workers | [skills/opencode-workers/SKILL.md](skills/opencode-workers/SKILL.md) |
| Rules every worker gets | [skills/opencode-workers/common.md](skills/opencode-workers/common.md) |
| Per-repo worker rules | put them in `<repo>/.agent-rules.md` |
