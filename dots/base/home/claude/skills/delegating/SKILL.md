---
name: delegating
description: How to brief agents, run them in parallel, and check finished work. Use before starting, briefing or resuming an agent, and before testing or checking a change.
---

# Delegating

"I" and "me" are the user; "you" is the main agent. The agent files hold the rules every agent follows, so a spec doesn't repeat them.

| Agent | Job | Runs on |
|---|---|---|
| `gather` | Finds facts, runs repros | The Claude agent (Haiku) |
| `implement` | Builds one spec | The Claude agent (Haiku) |
| `verify` | Checks a risky change once | The Claude agent (Haiku) |

- A model I name wins. In OpenCode itself, use its own agents.
- OpenCode (`opencode-workers`) only for a job where a mistake costs little and is easy to see, such as listing files or wording. Never for code, data or facts that a product relies on. It failed once? Use the Claude agent.
- Load the `opencode:opencode-workers` skill before the first OpenCode worker.
- A worker that replies `QUESTION:` has changed nothing yet. Answer it; a choice of mine goes to me first.
- Never `Explore`, `Plan` or `general-purpose` for these: they skip our rules.

## A spec has

- The files it owns, the behaviour, names, values and formats you decided, and the done condition by name or count. Pass on the path of `gather`'s details file, never its content: `implement` reads that and the code itself.
- My words quoted, with the full scope. What I didn't say is marked as not said.
- Outside facts it depends on, proven first, with where they were proven.
- 3-4 checks at most, only in the spec that finishes the work. A part that merges later gets lint and build only.
- For UI or behaviour: the steps to drive it and the expected result.
- What to prepare for you: screenshots, logs, output.

## Running agents

- One agent, one job. Resume it only to finish or fix that job.
- Ask `gather` for the answers you need to decide, not for the code. What it reports, you pay for.
- No time limit in a spec. They stop at `maxTurns`, so split bigger jobs.
- Parallel builds: each gets its own worktree in `.worktrees/` (ignored by git), test data and test instance. You merge their commits, reworded to our commit style.
- I correct a running agent's job: tell the agent first, then me.
- Wrong result: the spec was thin. Fix it and resume. A choice of mine or a usage limit: ask me.
- Stuck, or stopped without a report: tell me what happened in one line, then pick what is fastest:
  - You know what blocks it: remove that and resume the agent.
  - It is small, or only you have what it needs: do that part yourself. The rest of the work stays with agents.
  - It went the wrong way: start a new agent, with what was tried in the spec.
- An agent runs much longer than its job should take? Look at what it is doing. Stop it when it hangs, don't wait for its limit.

## Checking the work

- Agents started together are checked together, when the last one is done. Until then, only act on one that is stuck or asks; for the others, one line to me is enough.

1. Read the diff and open the lines the agent cites. A bare "verified" counts for nothing. Remove comments that break `code-rules`.
   - Before you say "all" or "every", have the whole code searched for what is missing.
2. Run one check per ask, on the merged code. The last `implement` runs it.
   - Real data, login, permissions, an API contract or merged parts: one `verify` agent does it instead.
   - UI or behaviour: ask me once if I am free to test, with a numbered list of what to do and what I should see. Not free? An agent runs it, never you: one run, one fix, one re-run, then stop and tell me.
   - Other systems, packaging and release builds: GitHub CI, not local copies. It needs a push, so ask.
3. Read the full output, not its tail, and look at screenshots yourself. A check that can't show the reported problem proves nothing.

- No tests for UI, fixed text, or output that varies. Test the code around them.
- Every app run has a kill limit (`timeout -s KILL <s>`) and leaves no process behind. Mock tools that write real data.
- Drive apps through one harness per repo, named in its instructions file. It waits for a ready signal, never a fixed sleep. None yet? Building it is its own part.
