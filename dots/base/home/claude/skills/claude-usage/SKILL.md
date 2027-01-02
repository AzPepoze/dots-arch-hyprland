---
name: claude-usage
description: Show what used the Claude limit, from the local Claude Code logs. Use when the user asks why usage is high or a limit was hit, which chat or model cost the most, or whether a change saved usage.
---

# Claude usage

Run `claude-usage` instead of writing a script over the logs. It changes nothing.

```
claude-usage                                   last 7 days
claude-usage --days 1
claude-usage --since "YYYY-MM-DD HH:MM" --until "YYYY-MM-DD HH:MM"
claude-usage --top 20 --json
```

## Reading it

- **Dollars only compare the parts.** They are list prices, not the user's bill, and the plan limit may weigh things differently. The real limit % is in the built-in `/usage`.
- **Re-read** is the chat's own history, sent again on every step. High: the chat is too long or has too many small steps.
- **New text** is command output, messages and skills. High: see "What filled the main chats", which is an estimate.
- **Written** is what the model wrote, thinking included.
- Why one limit was hit: start the range at the reset before it. "Limits hit" shows the times.
- Did a change help? Compare two ranges of the same length with similar work.

## What it can't see

- Other computers, claude.ai, and logs Claude Code already deleted (after 30 days by default). Say so when days are missing.
- A model listed under "No price": add it to the table in the script, from the pricing page named there.
