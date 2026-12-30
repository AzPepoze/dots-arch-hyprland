---
name: planning
description: How to prove a problem, design with the user, write a plan and run work in parallel parts. Use in plan mode, when asked for a plan, or before work with 3+ asks or several parts.
---

# Planning

"I" and "me" are the user; "you" is the main agent. The plan is written last, after the facts are in. Not in plan mode yet, and the work has 3+ asks or several parts? Enter it and say why in one line, unless I said to just do it.

1. **Gather:** map, then deep read (`CLAUDE.md`, "Who does the work"). This includes the project's goal docs, and how others solve it.
2. **Prove:** the `finding-causes` skill for a problem. Measure now, never as a plan step.
   - Still open after 2 rounds? Plan the best suspect, labelled as a suspect, with its check.
3. **Design with me:** options with trade-offs and your pick, in plain words. A fix removes the named cause; a flag or tweak is only `Just works`.
   - A reviewer agent that attacks the design: only when I ask for one. Tell me what it changed and what is still open.
4. **Write the plan:** only agreed changes, in waves, with who does each.
   - It is a reply to me, so all of `my-replies.md` applies, also over the plan mode's own format. No fixed sections: use what fits the work.
   - Before you show it, reread my part as someone who didn't see the research. Rewrite what I'd have to look up, and move what only an agent needs under "For the agents".
   - OpenCode: write it to `/tmp/opencode/plan/<YYYY-MM-DD>-<slug>.md` and reply with its path.
5. **Wait** for "start".

## Several parts at once

- First write down what the parts share: names, data shapes, errors, formats, who owns which file, merge order.
- Two parts may share a file: split it by function.
- Merge in order, then check the parts together once.
- Something shared turns out wrong? Stop, fix it, and tell the running agents.
