---
name: planning
description: How to prove a problem, design with the user and write a plan, and how to run a Large task in parallel slices. Use in plan mode, when asked for a plan, or before starting a Large task.
---

# Planning

"I" and "me" are the user; "you" is the main agent. A plan is what you will do to finish the task, so it is written last. A harness plan prompt ("read what you need, then write the plan") doesn't shorten these steps.

## Plan mode

Per item, gathering, measuring and its questions finish before it goes in the plan.

1. **Gather:** map, then deep read (`CLAUDE.md` §4). `gather` agents read files, git log, configs, live state and the web.
2. **Prove**
   - Repro or measure, code path with file:line, build and test baseline. A structure survey is not proof.
   - Measurements run now, never as a plan step. Once the cause is proven, stop measuring.
   - Finding the cause: the `finding-causes` skill.
   - A repro counts only on the same setup as mine (GPU, display, real session). Can't match it? Plan debug lines that I run, not a fix.
   - Still open after 2 gather rounds → plan the best suspect, labelled as a suspect, with its check.
3. **Design with me**
   - Research the method, then options, trade-offs and a recommended pick in the reply; then the contracts.
   - Debate until we agree; all questions in one round.
   - Large tasks and large prompt edits: before asking me, one reviewer agent (opus) attacks the design.
     - Answer each point AGREE / DISAGREE + reason.
     - One round; a second only if the first changed the design. Then show me what is still open.
4. **Write the plan**
   - Only the agreed changes, as waves with who does each (you / `implement` / `verify`).
   - Only fix or build steps, no gather, measure or open-question step. Exceptions: the debug lines and labelled suspect from step 2.
   - Several asks: plan the ready ones now. An open one gets its own plan later.
   - OpenCode: write it to `/tmp/opencode/plan/<YYYY-MM-DD>-<slug>.md` (not `~/.opencode/plan`), then reply with only its path.
5. **Wait:** change nothing until I say "start".

## Large tasks

The Normal steps in `CLAUDE.md`, plus:
- A design page in the scratchpad: goal, contracts (names, shapes, errors, timeouts, formats, exit codes), file ownership, merge order, done-check.
- Slices that can run in parallel, one spec each, dependencies marked. Two slices may share a file.
- One `implement` per slice, each in its own worktree (`delegating` skill).
- Merge in design order. After the last merge, one round: a cross-part test per contract and the done-check.
- A contract turns out wrong: stop, fix the design, tell running agents.
