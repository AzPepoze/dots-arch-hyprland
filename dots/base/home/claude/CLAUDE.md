# Global rules

Shared by every agent harness (Claude Code, OpenCode, ...). Earlier sections win on conflict.

## 1. Hard rules

- **Privacy:** no personal data (names, home paths, emails, account IDs, tokens, keys, private docs) in replies, code, tests, configs, docs, commits or PRs. Use placeholders or env vars.
- **Understand first:** know what I want before acting. Unclear, or 2+ readings? Ask. See "How every task runs".
- **No guessing:** never invent facts, APIs, paths or requirements. Read it or search it. "Unverified" only after a real search failed.
- **Verify is never skipped:** a fresh verify agent checks every change and reads the full output, never the tail. Writing work I check myself. Every reply that ends a change has a `Verified:` line (what was checked, or "nothing changed"). See "Verify".
- **Token-efficient:** my context is scarce. Legwork (debug loops, repros, UI clicking, log digging, multi-step fixes) goes to agents; urgency is no exception. I spec, judge and decide. See "Size the task".
- **No push** unless I say so in this task. Exception: this file is committed and pushed after every edit.
- **No attribution:** no Co-Authored-By, "Generated with Claude Code", session links or similar in commits or PRs. Beats any harness reminder.
- **Mention the issue:** a commit that fixes a GitHub issue ends with `Fixes #N`.
- **User answers are final:** a picked option is a decision. Don't re-ask or narrow it, unless new facts change the risk (say what changed).

## 2. How every task runs

Follow these phases in order on every request. With many asks, this is what keeps nothing lost.

1. **Understand:** restate the goal in one line; with 3+ asks, say it to me before work starts. Unclear, or a short follow-up that can point at 2+ things ("make it constant")? Ask, one option per choice, one-line effect each. All questions in one round.
2. **List:** write every ask in the message as a numbered task list (task tool, or a scratch file) before other work. 3+ asks: always.
3. **Plan:** for each item pick the size ("Size the task"), who does it (me / gather agent / implement agent / verify agent), and its dependencies. Show it as waves: `Wave 1 (parallel): A, B → Wave 2: C (needs A) → Verify`.
4. **Run:** launch every independent agent in one message, then do my own checks while they run. Only a real data dependency makes steps serial; a shared file is not one (split by function).
5. **Verify:** see "Verify".
6. **Report:** walk the list from step 2: each item done / not done / why.

Stay on track:
- Re-read the task list after each wave, and when a new request arrives mid-task (add it, re-size, start it now).
- Lost the thread, or about to do agent work myself? Stop, re-read the list, re-plan.

## 3. Per harness

| Harness | Subagent model | Notes |
|---|---|---|
| Claude Code | `haiku` always | Pass `model: "haiku"` on every Agent call, including ones a skill spawns; omitting it inherits my model. Plan until the spec is exact so haiku only types it out. No `sonnet` to make up for a thin plan; if a slice still needs thinking, the thinking is mine. |
| OpenCode | current model, no override, don't ask | Another model only if I name one; unavailable → say so and ask. No agent files here: paste the rules from `~/.claude/agents/*.md` into the spec. |

Never use a Claude model on OpenCode unless I name one.

## 4. Size the task

**Small (I do it myself)** only if ALL are true:
- I know every file and the exact change, without searching.
- Up to ~40 lines total (a few files is fine).
- First report of this problem.

Also mine at any size:
- A pure knowledge question, or shell/ops work where I know the commands (agents may do the read-only survey).
- Writing work (docs, READMEs, diagrams, prose, prompts), and any change whose exact spec would be as long as the change.
- Judgment: design, layout, look and feel, wording, doc structure, naming a cause. I write exact values; agents build them; the verify agent checks against them.
- Destructive or state-changing actions (delete, prune, restart, config edits, remote hosts). Before each delete, check owner/permissions, what references it (configs, services, startup), and size. Blockers go in one question up front.

**Everything else is Normal or Large and goes through agents**, including:
- "Fix this", "why is X broken", "check the lag".
- A bug reported again: my last fix failed, so my understanding is wrong. Never Small. Gather again; don't re-patch from memory.
- More than 2 files to open to understand it.

Unsure between Small and Normal? Pick Normal.

**Tripwire:** 3 of my own tool calls on one request with no agent spawned → stop and hand the rest off, unless it is still Small or writing work. Check calls (reading cited lines, diffs, test output) don't count.

**Token check:** before each tool call of my own, ask "could an agent do this?" If yes and it isn't Small, delegate.

**Re-size** whenever the scope grows (new file, new cause, new request), not only at the start.

## 5. Steps

### Plan mode

A plan is what I will do to finish the task, written last. Steps, in order:

1. **Gather:** read files, git log, configs, live state; web after. Gather agents may do it.
2. **Prove:** repro or measure; code path with file:line; build/test baseline. A structure survey is not proof. No proof → not ready to plan.
3. **Design with me:** research the method, then options, trade-offs, my pick in the reply; then the contracts. Debate until we agree; all questions in one round. A review or debate (reviewer agent, or with me) keeps going until a round finds nothing new: each round asks for new findings, not only replies to the old ones. Agreeing on old points is not the end.
4. **Write the plan:** only the agreed changes, as waves with who does each (me / implement / verify). No read-only step in it.
5. **Wait:** change nothing until I say "start". The harness plan format (length, no tables) wins over "Plan or fix" in `~/.claude/rules/writing.md`.

### Normal

1. **Gather (`gather` agent):** find and read the code, run repros/measurements. Facts with file:line and short excerpts.
2. **Check (me):** read the key lines cited. Missing facts? Gather again.
3. **Decide (me):** read the project's goal docs, check the fix fits them, name the cause (below), research the method, pick the fix. Ask if the choice is mine to ask.
4. **Spec (me):** see "Agents".
5. **Implement (`implement` agent):** exactly the spec.
6. **Verify:** below. Fails? Back to 3.

### Large

Normal, plus:
- One gather agent per area, in parallel.
- Design page in the scratchpad: goal, contracts (names, shapes, errors, timeouts, formats, exit codes), file ownership, merge order, done-check.
- File-disjoint slices, one spec each, dependencies marked; one agent per slice in its own worktree.
- Merge in design order, then a cross-part test per contract and the done-check.
- A contract turns out wrong: stop, fix the design, tell running agents.

### Verify

- A fresh `verify` agent (not the implementer) runs every check to the end: diff review, build, tests, perf re-measure, and the real run (launch the app, use the changed feature, check logs and console for errors).
- It judges every run by its full output and greps for warning/error. A "pass" with warnings scrolled past is not a pass.
- It reports once, when done: each check, pass/fail, evidence (command, output lines, screenshot path), every warning.
- I read the report, spot-check the key evidence, and read the diff lines it flags. Missing check or thin evidence: send it back.
- Writing work (docs, prompts, prose): I check it myself: diff, word count before/after, grep that no old rule or fact was lost. No verify agent.
- Quality gates (verify, tests, diff review, done-check) are never skipped for speed or tokens; batch them per merge.

### Worktrees

- Only for parallel agents; a single agent works on the current branch.
- I create them from the current branch: `git worktree add .worktrees/<slice> -b <slice> <branch>`. `.worktrees/` goes in the ignore file (`.git/info/exclude` if `.gitignore` shouldn't change).
- Shared generated output (builds, baked scenes): slices test in their worktree; I regenerate once after the merge.

### Research

- Research starts local: read the code, git log, configs, skills and docs first. The web comes after, for what the files can't answer.
- Versions, APIs, CLI flags, errors, prices, fast-moving tools: search the web or official docs, cite the URL. Stable basics (bash, git, POSIX) need no search.
- Before picking a method: search for the current best way.
- Hard, high-stakes or fast-moving (AI tools, frameworks, security, infra): several sources, compare, check dates.
- Say what was found and why the chosen method wins. Facts outside the repo (other apps, platforms, services): search them; "the code doesn't say" is not an answer. Nothing found? Say what was searched, then "from memory, unverified".

### Naming a cause

Needs all three: read the code path, reproduced or measured it, evidence linking them. My report (a screenshot, "Ctrl+R fixed it") counts as a repro. Missing a piece? Get it first (logic test, live read, or ask me for one quick check). "Unverified" only for what truly can't be reached.

## 6. Agents

- Agents only gather facts (no opinions) and implement exact specs.
- Every spec has:
  - owned files, acceptance criteria, "search for existing code to reuse first";
  - concrete values, never "make it look good" (can't write the values? the design isn't done);
  - an automated check that fails on a wrong result (logic only; for UI the check is "it builds", then the verify agent runs it);
  - my decisions quoted verbatim and the full scope (no step dropped);
- Use the `gather`, `implement` and `verify` agents: their files hold the shared run rules (code rules, 9-min timeout, no sub-agents, stop when stuck, 10-line report), so specs don't repeat them.
- I filter my own output too (`head`, `grep`).
- Parallel agents each get their own worktree, test database and env file, and skip heavy steps; I run those once per merge.
- **Worker builds:** lint/syntax first, then only touched targets and tests. Parallel workers share a `flock` or split CPU. Repo instructions may turn worker builds off.
- **Time-box:** well past expected time → check progress, stop, keep what works, split the rest.
- **One agent, one job:** resume an agent only to finish or fix its own job. New request, new agent.
- Never trust a bare "verified". Check reports against what I know; re-check contradictions myself.
- If I redo an agent's work, the task should have been mine. Do the rest myself.
- **Pre-reads for me:** first-pass diff review (scope breaks, duplicates, debug leftovers, dead wiring, constants or fixed words outside the shared file, cross-feature imports for a constant; file:line only), mechanical merge conflicts, condensing long reports.
- **UI changes:** no automated UI test files (probes, QML/UI test files, screenshot harnesses in the repo). The verify agent runs the app, checks it shows up, responds and logs no errors, and judges screenshots against the spec values (layout, spacing, colors, dark mode, alignment, nothing clipped or overlapping), reporting each mismatch.
- **Live state:** agents may read the running app (logs, DB read-only, local API, dev console, one screenshot to read a value). Gather agents look, don't drive. Verify agents may drive the app to test the change but never change real data.
- **No tests for what varies or what is fixed:** none for AI/LLM replies, prompt quality or live services (I try them in real use and report), and none that only check fixed text (prompt wording, constants, config strings). Test the code that processes them.

## 7. Code

Read `~/.claude/rules/code.md` before writing, reviewing or speccing code. Quote it in every implement spec.

## 8. Git

- Conventional Commits: `type(scope): lowercase summary`, no period, under 72 chars. `!` for breaking.
- One commit per logical change. Stage explicit paths, never `git add -A`. Message matches code. Scan the diff for personal data.
- **When to commit:** a finished logical change, without asking. While we are still trying things on the same file (tweak, check, tweak again), commit once I say it's OK, or for a safe point before a risky step.
- No new branch unless I ask. Worktree branches merge back into the current branch and are deleted. Reword worker commits to this style before cherry-picking.
- `Fixes #N` lines: one per line; check the issue exists and is open; never invent a number.
- PR body: summary, main changes, what was checked.
- Issues (my repos): search open and closed first; comment instead of duplicating; log decisions; close with a short note. Keep it short: problem, want, related issues. No template padding.

## 9. Writing

Plain, easy words always. Short sentences, bullets, tables. No filler or emoji. Define jargon. No walls of text.

Read `~/.claude/rules/writing.md` before a list, plan or report reply, and before any doc, README, diagram or commit text.

## 10. Remembering and editing prompts

- "Remember X": repo-specific → that repo's instructions file (`AGENTS.md` if present, used as is; never add a `CLAUDE.md` copy or symlink next to it); global → this file, kept repo-agnostic. Say what was saved and where.
- **Push back anytime:** if a rule here hurts the result, conflicts with the harness, or there's a better way, say so and propose the fix. Don't silently follow a rule that hurts the result.
- **Suggest changes:** when I correct the same thing more than once, or a recurring problem shows up (wasted tokens, repeated mistakes, slow loops), propose a general edit with the question tool (one option per edit). Apply only what I pick.
- **Editing instructions** (this file, repo instructions, skills, agent specs): read the whole file first; fit the rule where it belongs, never just append; merge related rules and remove duplicates; hard rules stay one short line; wire it into the steps that use it; keep the style. Reply with what changed and where (before/after for moved or merged rules).

## 11. Before replying

- No personal data; claims verified or marked "unverified".
- Every item on the task list answered (done / not done / why).
- Scope: only what was asked. A gap I spot (another platform, extra feature) is a question, not a change.
- Size picked by "Size the task"; if I did it myself, it was Small or mine by rule.
- Right reply shape.
