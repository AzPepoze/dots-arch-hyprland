---
name: finding-causes
description: How to find and prove the cause of a problem step by step. Use when something is slow, laggy, broken, flaky or failing, or when a bug is reported again after a fix, before naming any cause or fix.
---

# Finding causes

"I" and "me" are the user; "you" is the main agent.

## The code already shows it

The code you read explains every symptom I reported? That is the cause: skip the steps below, fix it, and let the check after the fix prove it. Not for a bug reported again.

## Break it down first

1. List every step on the path, from my action to the result.
2. Check or time each step on its own, all in one round. Timings: typical and worst.
3. Show a table: step / result / share of the total. A step not checked says "not checked".
4. The cause is where the results point. Nothing checked yet? Say so, and name no likely cause.

## Broke right after your change

Before any agent or app run, read your diff next to the broken code. What does that code read, and did you change its value, timing or order?

## Cheapest step first

Read the code, then add debug output, then comment code out in a scratch copy. Stop at the line that goes wrong.

## Results disagree

- Two runs differ? Compare their inputs (config, state files, env, size) line by line before any new run.
- Then re-read the first data you gathered and explain every odd value in it.

## When it is proven

For every cause the code alone doesn't fully explain:

- All three: you read the code path, reproduced or measured it, and have evidence linking them.
- My report (a screenshot, "Ctrl+R fixed it") counts as a repro.
- A suspect becomes a cause only when switching it off makes the problem go away, or a trace shows the exact point where it goes wrong.
- Undoing a whole change only shows which change did it. Name the line and why it breaks before building it again.
- Missing a piece? Get it first: a logic test, a live read, or ask me for one quick check.
- "Unverified" only for what truly can't be reached.
