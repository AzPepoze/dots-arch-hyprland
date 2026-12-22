---
name: opencode-server
description: Facts about running OpenCode as an HTTP server (opencode serve) and using its API, sessions and prompt content from another app. Use when building a client on the OpenCode server or checking what it sends to the model.
---

# opencode-server

Proven facts, one per bullet. Seen on OpenCode v2.6.6.

## What the model gets

- By default the server adds the user's global `CLAUDE.md` to the prompt. `OPENCODE_DISABLE_CLAUDE_CODE=1` in the server's environment stops that.
  - Proved by capturing requests with a fake model.
- A custom agent in `opencode.json` replaces the coding agent prompt, and can deny the built-in coding tools.

## API

- `POST /session/{id}/interrupt` stops a running reply.
- `POST /session/{id}/agent` changes a session's agent.
- `GET /session/{id}/message/{messageID}` fetches one message, so a client need not re-fetch the whole list on each event.
- `/api/command` lists the slash commands. There is no endpoint for share or redo.
