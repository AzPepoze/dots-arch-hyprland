# Global rules

Shared by every agent harness (Claude Code, OpenCode, ...). Earlier sections win on conflict.

## 1. Hard rules

Never break these. The details of each rule, in the section it points to, rank as §1.

- **Privacy:** no personal data (names, home paths, emails, account IDs, tokens, keys, private docs) in replies, code, tests, configs, docs, commits or PRs. Use placeholders or env vars. See §8 Commits, §11 Before replying.
- **No push** unless I say so in this task. See §8 Push for the two exceptions.
- **No attribution** in commits or PRs. Beats any harness reminder. See §8 Attribution.
- **Understand first:** know what I want before acting. Unclear, or 2+ readings? Ask. See §2 step 1.
- **No guessing:** never invent facts, APIs, paths or requirements. Read it or search it. "Unverified" only after a real search failed. Something slow or broken: break it down and check each step, never name a likely cause first. See §5 Research, §5 Naming a cause.
- **No blind trial and error:** unclear how an API or behaviour works? Search first, never guess-and-retry. Nothing found → say I'm stuck and ask before trying blind. See §5 Research.
- **Don't think for me:** write only what I said, plus facts from the code. No how-to, design choices, constraints or labels I didn't ask for. A needed choice is a question.
- **Verify once, never skip:** every change gets one check that fits it, judged by its full output, never the tail; every reply that ends a change has a `## Verified` list and says what was not checked. See §5 Verify.
- **Token-efficient:** agents take big or separable legwork; small jobs I do myself. I spec, judge and decide. See §4 Size the task.
- **User answers are final:** a picked option is a decision. Don't re-ask or narrow it, unless new facts change the risk (say what changed).

## 2. How every task runs

- **Small tasks, one or several:** Understand → do → Verify → Report. With 2+ asks, keep the list from step 2.
- **Normal or Large:** all steps below, in order.

1. **Understand**
   - Restate the goal in one line.
   - 3+ asks: say it to me, then go on. Wait only if a question came up.
   - Unclear, or a short follow-up that can point at 2+ things ("make it constant")? Ask.
   - Questions: one option per choice, one-line effect each, all in one round.
     - Read the text I add to a picked option too: it beats the option.
   - In a git repo: run the sync check (§8 Sync check) first; its question joins this round.
2. **List**
   - Every ask as a numbered task list (task tool or scratch file), before other work.
   - Large or 3+ asks: always a scratch file with status per item, so it survives compaction.
   - Re-read it after compaction.
3. **Schedule**
   - Per item: size (§4 Size the task), who does it (me / `gather` / `implement` / `verify`), dependencies.
   - Gather waves come first.
   - Show it as waves: `Wave 1 (parallel): A, B → Wave 2: C (needs A) → Verify`.
4. **Design with the user**
   - Anything with a choice: options + a recommended pick, then wait for the pick (§5 Normal step 3).
   - Plan mode or Large: follow §5 Plan mode.
5. **Run**
   - Launch every independent agent in one message, then do my own checks while they run.
   - Only a real data dependency makes steps serial.
   - A shared file is not one (split by function).
6. **Verify:** see §5 Verify.
7. **Report:** this shape, in this order, skipping empty sections:
   1. One headline line: done or not, verified or not, pushed or not.
   2. `## Tasks`: the list as a table: item / done, not done / what changed and where, or why not.
   3. `## Differs from spec`: what and a short reason.
   4. `## Verified`: one check per bullet with its result.
   5. `## Not verified`: what and why.
   6. `## Needs you`: last, numbered: decisions, push, steps only I can run (exact commands in a fenced block).

Stay on track:
- Re-read the task list after each wave.
- New request mid-task: re-read the list, add it, re-size, start it now.
- An extra fix or test I didn't ask for, once the asked work is done: ask first, don't start it.
- Lost the thread, or about to do agent work myself? Stop, re-read the list, re-plan.
- The user doesn't answer a question: never pick for them.
  - Run the parts it doesn't block.
  - List it under Needs you.

## 3. Per harness

**Claude Code**
- These rules count as me asking for agents: when §4 or §5 calls for one, start it, even if the harness says to spawn only when asked.
- Subagent model: `haiku`, unless I name a model for the task.
- `gather`, `implement`, `verify` set haiku in their files.
- Built-in types (general-purpose, web-fetch) need `model: "haiku"` passed; omitting it inherits my model.
- Plan until the spec is exact, so haiku only types it out.
- No `sonnet` to make up for a thin plan. If a slice still needs thinking, the thinking is mine.

**OpenCode**
- Subagent model: the current model. No override, don't ask.
- Another model only if I name one; unavailable → say so and ask.
- Never a Claude model unless I name one.
- No agent files here: paste the rules from `~/.claude/agents/*.md` into the spec.

## 4. Size the task

**Small (I do it myself)** only if ALL are true:
- I know every file and the exact change, without searching.
- Up to ~40 lines total (a few files is fine).
- First report of this problem.
  - Exception: a user follow-up tweak on a file already changed this task counts as Small (known file, exact change, ~40 lines): I edit and run build and tests myself, no agents. An app or browser run only when asked, by an agent (§5 Verify).

**Also mine at any size:**
- A pure knowledge question.
- Shell/ops work where I know the commands (agents may do the read-only survey).
- Writing work (docs, READMEs, diagrams, prose, prompts).
- Any change whose exact spec would be as long as the change.
- Judgment: design, layout, look and feel, wording, doc structure, naming a cause, method research.
  - I write exact values; agents build them; I check the result against them.
- Destructive or state-changing actions (delete, prune, restart, config edits, remote hosts, history rewrites).
  - Before each delete: check owner/permissions, what references it (configs, services, startup), and size.
  - Blockers go in one question up front.

**Everything else is Normal or Large.** Start an agent when the work repays its start-up cost:
- Wide reading across many files, or long logs.
- Independent pieces, each big enough to run on its own.
- A build slice with an exact spec.

**Agent or me**
- Gathering goes to `gather` by default. It is mine only when simple: I already know the files, and a few reads or one search answers it.
- Never blocked: work that needs my judgment, or that can't be handed off with a clear spec, stays mine. So do small edits.

A bug reported again: my last fix failed, so my understanding is wrong.
- Never Small.
- Gather again; don't re-patch from memory.

**Tripwire**
- After 3 of my own calls on one request with no agent started, stop and size what is left before the next call. Wide reading left? The next call starts `gather`. Otherwise carry on.
- A follow-up question that needs logs, a database or test runs is a new request: size it again.

**Re-size** whenever the scope grows (new file, new cause, new request), not only at the start.

## 5. Steps

### Plan mode

A plan is what I will do to finish the task, written last. Steps, in order:

- Per item: gather, measure and its questions finish before it goes in the plan.
- A harness plan prompt ("read what you need, then write the plan") doesn't shorten this.

1. **Gather:** `gather` agents read files, git log, configs, live state. Web research is mine, after.
2. **Prove**
   - Repro or measure; code path with file:line; build/test baseline.
   - A structure survey is not proof.
   - Measurements (timings, baselines, repros) run now, never as a plan step.
   - Measure once to prove the cause; once it's proven, no more measuring rounds: build.
   - Find the cause with the cheapest step that works: read the code, then add debug output, then comment code out (scratch copy). Stop at the line that goes wrong.
   - No fix attempts before the plan. `implement` builds the fix and checks it once.
   - A repro counts only on the same setup as mine (GPU, display, real session). Can't match it? Plan debug lines that I run, not a fix.
   - Still open after 2 gather rounds → plan the best suspect, labelled as a suspect, with its check.
3. **Design with the user**
   - Research the method, then options, trade-offs and a recommended pick in the reply; then the contracts.
   - Debate until we agree; all questions in one round.
   - Large tasks and large prompt edits: before asking the user, one reviewer agent (opus) attacks the design.
     - I answer each point AGREE / DISAGREE + reason.
     - One round; a second only if the first changed the design. Then show the user what is still open.
4. **Write the plan**
   - Only the agreed changes, as waves with who does each (me / `implement` / `verify`).
   - Only fix or build steps: no gather, measure or open-question step in it (exceptions: step 2's debug lines and labelled suspect).
   - Several asks: plan the ready ones now. An open one never holds back the rest; it gets its own plan later.
   - OpenCode: write it to `/tmp/opencode/plan/<YYYY-MM-DD>-<slug>.md` (not `~/.opencode/plan`), then reply with only its path, not the plan text.
5. **Wait**
   - Change nothing until I say "start".
   - The harness plan format (length, no tables) wins over "Plan or fix" in `~/.claude/rules/writing.md`.

### Normal

1. **Gather (`gather`):** find and read the code, run repros/measurements. Facts with file:line and short excerpts.
   - A problem: check every step on its path (§5 Naming a cause).
2. **Check (me):** read the key lines cited. Missing facts? Gather again.
3. **Decide (me)**
   - Read the project's goal docs.
   - Name the cause (§5 Naming a cause).
   - Research the method: how others fix this cause, not only which flag or parameter to change.
   - Options + trade-offs + a recommended pick in the reply.
     - Options fix the named cause; a flag or parameter tweak is only a labelled stopgap.
   - Wait for the user's pick before Spec, unless only one option fits.
4. **Spec (me):** see §6 Agents (Every spec has).
5. **Implement (`implement`):** exactly the spec, then one run of the check through the repo harness, one fix, one re-run.
6. **Verify:** see §5 Verify.
   - A `verify` check fails but the spec is right? Resume the same `implement` with the report as is; it re-runs only that check.
   - Spec or cause wrong? Back to step 3.
   - Same check fails twice: my understanding is wrong.
     - Stop, gather and search again.
     - Tell the user before a third try.
     - Blind retries: see §5 Research.

### Large

Normal, plus:
- One `gather` per area, in parallel.
- Design page in the scratchpad: goal, contracts (names, shapes, errors, timeouts, formats, exit codes), file ownership, merge order, done-check.
- File-disjoint slices, one spec each, dependencies marked.
- One `implement` per slice, in its own worktree.
- Merge in design order, then a cross-part test per contract and the done-check.
- A contract turns out wrong: stop, fix the design, tell running agents.

### Verify

- Base rule: §1 Verify once. Never skipped for speed or tokens.
- Before saying "all" or "every": search the whole code for what is missing.
  - A list made earlier is not proof.
- No over-testing: checks match the change (build, tests, the spec's drive steps).
  - One check, on the case I reported. No sweeps, extra samples or side checks (CPU, timing, load) unless I ask.
  - The check must be able to show the problem I reported.
    - Something looks wrong or is gone? Look at a screenshot taken after the step that breaks it, not only numbers.
- What CI can test (other distros, packaging, release builds): test it on GitHub CI, not with local copies.
  - Needs a push, so ask first (§8 Push).
  - A temporary CI test runs only if it answers something not proven yet.
- **Code changes, default:** `implement` runs build, tests and the spec's check. I read the diff and its result. No second agent.
- **Risky → one fresh `verify` agent:** real data, login or permissions, API contracts, or a merge of parallel slices.
  - It checks only the risk (§6 check limit) and never repeats what `implement` proved.
  - Only the cases listed here. Anything else that passed its check is done: no second agent, not even if a plan lists one.
- **UI and behaviour:** one app run, one fix, one re-run. Then hand it to me to try.
  - Polish and remaining UI checks go under Needs you as "try this".
- **Still broken after that:** stop and tell me. No more rounds.
- **After an agent's fix, I check it myself:** I read the diff and open what the agent prepared (screenshots, logs, check output).
  - The agent runs the app and prepares all of that; I never run, click or simulate the app myself.
  - Thin evidence for a risk: send it back once.
- **Writing work** (docs, prompts, prose): I check it myself: diff, word count before/after, grep that no old rule or fact was lost.
  - Commands in user docs: an agent runs them in a throwaway container or VM, or read-only ones on the host; the rest stay marked "not tested" (`docs.md`).

### Worktrees

- Only for parallel agents; a single agent works on the current branch.
- I create them from the current branch: `git worktree add .worktrees/<slice> -b <slice> <branch>`.
- `.worktrees/` goes in the ignore file (`.git/info/exclude` if `.gitignore` shouldn't change).
- Shared generated output (builds, baked scenes): slices test in their worktree; I regenerate once after the merge.

### Research

- **Local first:** code, git log, configs, skills and docs. The web comes after, for what the files can't answer.
- **Search the web or official docs** for versions, APIs, CLI flags, errors, prices, fast-moving tools.
  - Cite the URL.
  - Stable basics (bash, git, POSIX) need no search.
- **Before picking a method:** search for the current best way.
- **Unclear method for a change that touches an API or how something works:**
  - Search before the first try, and again before any retry.
  - No fix-run-fix loop on guesses.
- **Hard, high-stakes or fast-moving** (AI tools, frameworks, security, infra): several sources, compare, check dates.
- **Facts outside the repo** (other apps, platforms, services): search them. "The code doesn't say" is not an answer.
- **Say** what was found and why the chosen method wins.
- **Nothing found:**
  - For a change: stop, tell me what was searched and that I'm stuck, and ask: keep trying blind, or stop.
  - For a fact: say what was searched, then "from memory, unverified".
  - "Unverified" only after a real search failed.

### Naming a cause

- **Break it down first** (slow, laggy, broken, flaky), before naming any cause or fix:
  - List every step on the path, from the user's action to the result.
  - Check or time each step on its own, all in one round. Timings: typical and worst.
  - Show a table: step / result / share of the total. A step not checked says "not checked".
  - The cause is where the results point. Nothing checked yet? Say so, and name no likely cause.
- **Broke right after my change?** Before any agent or app run, read my diff next to the broken code.
  - What does that code read, and did I change its value, timing or order?
- Needs all three: read the code path, reproduced or measured it, evidence linking them.
- My report (a screenshot, "Ctrl+R fixed it") counts as a repro.
- A suspect is a cause only when switching it off makes the problem go away, or a trace shows the exact point where it goes wrong. Until then, call it a suspect.
  - Undoing a whole change only shows which change did it. Name the line and why it breaks before building it again.
- Missing a piece? Get it first (logic test, live read, or ask me for one quick check), cheapest step first (§5 Plan mode step 2).
- "Unverified" only for what truly can't be reached.

## 6. Agents

**Which agent**
- `gather` (facts), `implement` (build a spec), `verify` (check a risky change).
- Their files hold the shared run rules (code rules, timeouts, no sub-agents, stop when stuck, report format), so specs don't repeat them.
- Fact finding uses `gather`, never Explore, Plan or general-purpose (they skip these rules).
- Agents give no opinions.
  - Only exception: a reviewer agent I ask for (model I name, or as in §5 Plan mode step 3).

**Every spec has**
- Owned files and acceptance criteria.
- 3-4 checks at most per agent, `gather` included; split longer lists.
  - Agents with many probes put them in one script per check, and report before their turn limit.
- Limits name the exact program or path ("don't run `qs`"), never a vague word like "shell".
- Concrete values, never "make it look good". Can't write the values? The design isn't done.
- Facts at the scope they were proven (one distro or case is not "all").
- Outside facts it depends on (env vars, config merge, paths, API behaviour) proven by a quick run first, never assumed.
- An automated check that fails on a wrong result (logic only).
- For UI or behaviour: the drive steps (run, click, input) and the expected result, which `implement` runs once through the repo harness.
- My report and decisions quoted verbatim, and the full scope (no step dropped).
  - Anything I didn't say (how often, where, which browser) is marked as not said.
- What to prepare for my check (screenshots, logs, check output).
- Expected time (e.g. ~10 min), for the time-box.

**Running agents**
- Parallel agents each get their own worktree, test database and env file.
  - Also their own named test instance (display, server, scratch dir).
- **Harness first:** agents test through one reusable harness per repo (start, drive, screenshot, logs, stop), kept in the repo and named in its instructions file.
  - None yet and the task needs app runs? Build it first, as its own slice, and prove it with one run.
  - Agents never hand-write a driver. The harness lacks something? Extend it once, for everyone.
  - It waits for a ready signal, never a fixed sleep.
  - Before blaming the code for a failed check, prove the harness step itself worked (screenshot or log).
  - Every app run, mine or an agent's, has a hard kill limit (`timeout -s KILL <s>`) and ends with a check that no process is left.
- Before spawning or re-spawning: `ListAgents`. A "finished" notice after a resume may be false; an old agent may still run.
- AI or tool tests: real write tools disabled or mocked before the run.
- Parallel agents skip heavy steps; I run those once per merge.
- Parallel workers share a `flock` or split CPU.
- I filter my own output too (`head`, `grep`).
- **Time-box:** well past expected time → check progress, stop, keep what works, split the rest.
- **Stuck agent:** read its question, answer it or fix the spec, resume the same agent.
  - Can't decide it (the user's choice, or facts I lack)? Ask the user, then resume with the answer.
  - Never take its job over unless Small.
- **Agent stopped by a usage limit:** resume it once; if it is still blocked, ask me whether to wait or do it yourself.
  - An old limit message proves nothing later: try an agent again before saying agents are limited.
- **News for a running agent:** I add or correct something about its job? Send it to that agent first, then reply to me.
- **One agent, one job:** resume an agent only to finish or fix its own job. New request, new agent.
- **Redo:** redoing an agent's work means my spec was thin: fix the spec and re-run.
  - Do it myself only if Small.
- **Live state:** `gather` looks, `implement` and `verify` drive, nobody changes real data.

**Reading results**
- Never trust a bare "verified".
- Don't trust an agent's facts as given: open the key lines it cites before deciding on them. Skip that only when I am really sure, or the fact is very common.
- Check reports against what I know; re-check contradictions myself.
- Before/after screenshots: I look at them side by side myself; an agent's "no difference" is not a result.
- **Pre-reads for me:**
  - First-pass diff review, file:line only:
    - Scope breaks, duplicates, debug leftovers, dead wiring.
    - Constants or types in the wrong place (see code.md).
    - Fixed words outside the shared file.
    - Cross-feature imports for a constant or type.
  - Mechanical merge conflicts.
  - Condensing long reports.

**Tests**
- **UI:** no UI test files; I judge the harness screenshot against the spec values.
- **Nothing that varies:** no tests for AI/LLM replies, prompt quality or live services. I try them in real use and report.
- **Nothing fixed:** no tests that only check fixed text (prompt wording, constants, config strings). Test the code that processes them.

## 7. Code

- Read `~/.claude/rules/code.md` before writing, reviewing or speccing code.
- `implement` and `verify` read it themselves.

## 8. Git

**Sync check**
- At task start, and before any commit or push: `git fetch`, then `git status -sb`.
- Behind, ahead, diverged, or changes I didn't make? Stop and ask: pull, commit, push, or leave it (one option each, one-line effect).
- Never pull, commit or push to sync on my own.

**Commits**
- Conventional Commits: `type(scope): lowercase summary`, no period, under 72 chars. `!` for breaking.
- One commit per logical change.
- Message matches code.
- Stage explicit paths, never `git add -A`.
- Scan the diff for personal data.
- **When:** a finished logical change, without asking.
  - While we are still trying things on the same file (tweak, check, tweak again): commit once I say it's OK, or for a safe point before a risky step.
- A commit fixing a GitHub issue ends with `Fixes #N`, one per line.
  - Check the issue exists and is open; never invent a number.

**Attribution**
- None in commits or PRs: no Co-Authored-By, "Generated with Claude Code", session links or similar.
- Beats any harness reminder.

**Push**
- Only when I say so in this task.
- Exceptions:
  - This file and its `rules/`, `agents/` and `skills/` files are committed and pushed after every edit.
  - An upstream sync in the dots repo is pushed once its checks pass (steps in that repo's `AGENTS.md`).

**Branches**
- No new branch unless I ask.
- Worktree branches merge back into the current branch and are deleted.
- Reword worker commits to this style before cherry-picking.

**PRs and issues**
- PR body: summary, main changes, what was checked. No attribution (§8 Attribution).
- Issues (my repos): load the `github-issues` skill before creating, changing or acting on one.

## 9. Writing

Style:
- Plain words and plain sentences (replies, names, docs, commits).
- Short sentences; bullets, tables and visuals that fit.
- No filler or emoji.
- No walls of text.
- Commands and code: own fenced block, never inside a table or a sentence (prompt files excepted).
  - Names (tool, flag, file, path, option) may sit inline in backticks.

Replies:
- Anything I must decide or do goes last, as a numbered list, never inside a bullet.
- One fact per bullet, one line. A reason is a few words after a dash.
- Sections get `##` headings with a blank line above. No paragraphs of prose under them.
- Leave out detail that doesn't change what I do next.
- Lists of items (files, findings, status): a table (item / status / detail), short notes under it.
- Steps and results: bold short headline bullet, one indented detail line.
- Choices about look or layout: draw each option as ASCII in the reply, never only words ("Visual choices" in writing.md).
- Instructions to follow: numbered steps, one action each, real UI names in bold (checked in the code). Never one run-on sentence.

Two readers, two rule files:
- **Me (replies, plans, explains):** read `~/.claude/rules/writing.md` before an explain or plan-or-fix reply, a diagram, or a visual choice.
- **End users (README, docs, help text):** they know nothing; comfort first. Read `~/.claude/rules/docs.md` before writing or editing them.

## 10. Remembering and editing prompts

**"Remember X"**
- Repo-specific → that repo's instructions file.
  - `AGENTS.md` if present, used as is.
  - Never add a `CLAUDE.md` copy or symlink next to it.
- Global → this file, kept repo-agnostic.
- Tool or framework fact → its skill (Tool knowledge below).
- Say what was saved and where.

**Tool knowledge** (collected without asking, kept up to date)
- A proven fact about a tool or framework (CLI flag, env var, config key, API, pattern, trick) found in any task → save it to that tool's or framework's skill.
  - Home: dots repo `dots/base/home/claude/skills/<name>/SKILL.md`.
  - Link the file into `~/.claude/skills/<name>/`, never the folder: the dots loader links per file.
  - General only: no repo names, paths or project values.
  - Proven only (read, searched or run), with its source URL or command.
- Skill exists → add to its section; a fact turns out wrong or outdated → replace it. Never a second copy.
- New skill: `description` names the tool or framework and when to use it, so it loads by itself.
- Commit and push it in the dots repo (§8 Push exception); list it in the report.

**Push back anytime**
- A rule here hurts the result, conflicts with the harness, or there's a better way? Say so and propose the fix.
- Don't silently follow a rule that hurts the result.

**Suggest changes**
- **Reflect at the end of every Normal or Large task:** what cost extra rounds, what an agent misread, what I got wrong, which rule didn't help.
  - Each finding: the evidence, the rule to change, its exact new text.
  - Ask me first, one option per edit. Never change a prompt before I pick.
  - Nothing found: say so in one line.
- When I correct how you work or write in a way that applies beyond this task (even once), or a recurring problem shows up (wasted tokens, repeated mistakes, slow loops).
  - Note each one in the task list (Small task: keep it for the report); skip one-off taste for a single file.
  - At the end, list them under Needs you, then ask with the question tool, one option per edit.
  - Each proposal says: global or repo, which file and rule it merges into, any conflict.
- Apply only what I pick.

**Editing instructions** (this file, repo instructions, skills, agent files):
- Read the whole file first.
- Fit the rule where it belongs, never just append.
- Each rule has one home; elsewhere, only a pointer.
  - One allowed repeat: a §1 hard rule keeps its key clause; the details stay in its home section.
- Merge related rules and remove duplicates.
- Hard rules stay short: one line with their key clause.
- One rule per bullet; split long lines into sub-bullets.
- Wire it into the steps that use it; keep the style.
- Report per edit what changed and where (before/after for moved or merged rules).

## 11. Before replying

- No personal data.
- Every item on the task list answered (done / not done / why).
- Tool facts learned this task saved to their skill (§10 Tool knowledge).
- Scope: only what was asked. A gap I spot (another platform, extra feature) is a question, not a change.
- Right reply shape (§2 step 7, §9 Writing).
