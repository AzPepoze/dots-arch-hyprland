---
name: delegating
description: How to write a spec for a subagent, run agents in parallel worktrees, handle stuck or stopped agents, and check their results. Use before writing a spec for, starting or resuming any subagent.
---

# Delegating to agents

"I" and "me" are the user; "you" is the main agent. The agent files already hold the shared run rules (code rules, timeouts, no sub-agents, stop when stuck, report format), so specs don't repeat them.

## Every spec has

- Owned files and acceptance criteria.
- The check, only in the spec that finishes the work (`CLAUDE.md` §5 Verify). A slice that gets merged later says: lint and build, no tests, no app runs.
- 3-4 checks at most, `gather` included; split longer lists. Many probes → one script per check.
- Limits that name the exact program or path ("don't run `qs`"), never a vague word like "shell".
- Concrete values, never "make it look good". Can't write the values? The design isn't done.
- Facts at the scope they were proven (one distro or case is not "all").
- Outside facts it depends on (env vars, config merge, paths, API behaviour), proven by a quick run first.
- An automated check that fails on a wrong result (logic only).
- For UI or behaviour: the drive steps (run, click, input) and the expected result.
- My report and decisions quoted verbatim, with the full scope. Anything I didn't say (how often, where, which browser) is marked as not said.
- What to prepare for your check (screenshots, logs, check output).
- The done condition: every file or item to cover, by name or count.

## Running agents

- Run `ListAgents` before starting or restarting one. A "finished" notice after a resume may be false.
- **One agent, one job:** resume an agent only to finish or fix its own job. New request, new agent.
- **Opinions:** agents give none, except a reviewer agent I ask for or the `planning` skill calls for.
- **Live state:** `gather` looks, `implement` and `verify` drive, nobody changes real data.
- **No time limit on a job:** agents can't sense time and quit early. A job ends when its done condition is met; a report that misses items goes back to the same agent.
- Agents stop at a turn limit (`implement` 60, `verify` 40, `gather` 40): split a job that needs more, and tell them to batch commands.
- **Stuck:** answer its question or fix the spec, then resume the same agent. My choice, or facts you lack → ask me first.
- **Redo:** a wrong result means the spec was thin. Fix the spec and re-run.
- Don't take over an agent's job unless it is Small.
- **A `verify` check fails but the spec is right:** resume the same `implement` with the report as is; it re-runs only that check. Spec or cause wrong → decide again.
- **Usage limit:** resume it once; still blocked → ask me whether to wait or do it yourself. Try an agent again later before saying agents are limited.

## Parallel agents

- Each gets its own worktree, test database, env file and named test instance (display, server, scratch dir).
- They lint and build only; tests and app runs happen once, after the last merge. They share a `flock` or split the CPU.
- A single agent works on the current branch, without a worktree.

Worktrees:
- Create from the current branch: `git worktree add .worktrees/<slice> -b <slice> <branch>`.
- `.worktrees/` goes in the ignore file (`.git/info/exclude` if `.gitignore` shouldn't change).
- Shared generated output (builds, baked scenes): regenerate once after the last merge.
- Reword worker commits to the commit style before cherry-picking.

## Test harness

- Agents test through one reusable harness per repo (start, drive, screenshot, logs, stop), kept in the repo and named in its instructions file.
- None yet and the task needs app runs? Build it first in the repo's `.agents/` folder, as its own slice, and prove it with one run.
- Agents never hand-write a driver. Something missing → extend the harness once, for everyone.
- It waits for a ready signal, never a fixed sleep.
- Before blaming the code for a failed check, prove the harness step itself worked (screenshot or log).

## Reading results

- Open the key lines an agent cites before deciding on them. Skip that only when the fact is very common or you are really sure.
- Check reports against what you know; re-check contradictions yourself.
- Look at before/after screenshots side by side yourself; an agent's "no difference" is not a result.
- Before merging an agent's work, list the comment lines its diff adds; remove each one that is not a non-obvious why.
- Thin evidence for a risk: send it back once.
- `verify` never repeats what `implement` already proved.
- Agents may pre-read for you:
  - First-pass diff review, file:line only: scope breaks, duplicates, debug leftovers, dead wiring, and constants, types or fixed words in the wrong place (`code-rules` skill).
  - Mechanical merge conflicts, and condensing long reports.
