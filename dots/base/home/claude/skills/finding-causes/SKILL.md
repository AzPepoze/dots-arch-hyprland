---
name: finding-causes
description: How to find and prove the cause of a problem. Use when something is slow, laggy, broken, flaky or failing, or a bug is reported again, before naming any cause or fix.
---

# Finding causes

"I" and "me" are the user; "you" is the main agent. `gather` agents do the reading and the runs.

1. **Read what happened first:** the log or transcript of the run that failed, and your own diff if it broke after your change.
2. **Read the code** that writes and reads the wrong value, in the installed version, libraries included.
   - It explains every symptom I reported? That is the cause: fix it. Not for a bug reported again.
3. **Otherwise break it down:** list every step from my action to the result, and check or time each one in one round. Show a table: step, result, or "not checked". Nothing checked yet? Name no likely cause.
4. **Prove it:** switching the suspect off removes the problem, or a trace shows the exact point. Until then call it a suspect.

- Two runs differ? Compare their inputs before a new run.
- What I saw counts as a repro. Yours counts only on the same setup as mine; can't match it, add debug lines that I run.
- Undoing a whole change shows which change did it, not why. Name the line.
