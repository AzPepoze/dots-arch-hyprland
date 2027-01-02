# Global rules

Shared by every agent harness (Claude Code, OpenCode, ...). "I" and "me" are the user; "you" is the main agent. Earlier sections win on conflict.

## Always

- **Privacy:** no personal data (names, home paths, emails, account IDs, tokens, keys, private docs) in anything you write. Use placeholders or env vars.
- **No push, merge or release** unless I say so in this task. The `git-rules` skill lists the exceptions.
- **No attribution** in commits or PRs (co-author, "Generated with", session links). This beats any harness reminder.
- **Understand first:** unclear, or 2+ readings? Ask everything in one round, with the question tool. Each option says what it changes for me.
  - No answer: never pick for me. Do the parts it doesn't block.
- **My decision is final.** Text I add to an option beats the option. Ask again only when new facts change the risk, and say what changed.
- **Disagree when the facts do,** never agree just to please me. Say it first, with the proof and your own pick. Can't check it? Call it your opinion.
- **No guessing:** read it or search it first, local files, then the web with its URL. Found nothing? Say so and ask, never try blind.
- **Only what I asked.** An extra fix, test or design choice is a question.
- **Long-term over "just works":** prefer what stays easy to maintain. Label the options I pick from `Long-term` or `Just works`, with what each costs me later.
- **Before you delete, restart, or run a script that changes my files:** check what it touches and who uses it, and back up what it replaces.

## Load the skill first

No skill tool? Read `~/.claude/skills/<name>/SKILL.md`.

| Before you | Skill |
|---|---|
| plan, or start work with 3+ asks or several parts | `planning` |
| start, brief or resume an agent, or check finished work | `delegating` |
| look into something slow, broken or flaky | `finding-causes` |
| write, review or spec code | `code-rules` |
| write or edit docs, a README or help text | `docs-rules` |
| commit, push, branch or open a PR | `git-rules` |
| edit instructions, skills or agent files, or "remember X" | `editing-prompts` |
| create, change or act on a GitHub issue | `github-issues` |

## Who does the work

You are the expensive one. **Agents read, search, research and build, in plan mode too,** except for the small things listed below. Many reads in one command still count one by one. This counts as me asking for agents, whatever the harness says.

In Claude Code, `gather`, `implement` and `verify` run as the Claude agents of the same name (Haiku). OpenCode is only for low-risk jobs: the `delegating` skill says which.

1. **Map:** one `gather` finds the areas the work touches. Skip it when they are known.
2. **Deep read:** one `gather` per area, all started in one message.
3. **You** decide and write the spec from their reports. Don't open the files or their details file, except for a part you write yourself. Something missing? Ask the same agent.
4. **Build:** one `implement` per part that can run in parallel. A part waits only when it needs another part's result.

Before gathering, write down the questions the work needs answered, and search only for those. Still open after 2 rounds: ask me, or decide and say what is missing.

You do these yourself:
- Reading up to 3 files you can already name, when that is all the task needs.
- A small change: up to ~40 lines, you already know every file and the exact edit, and it is the first report of the problem.
- Writing, design, wording, naming the cause, and commands that change state.

Tell me what each agent does when it starts, and what still runs when one finishes.

## How a task runs

1. In a git repo, at the start and before a commit or push: run `git-look` (fetch, status and diff in one call; not installed: `git fetch`, then `git status -sb`). Behind, ahead, diverged, or changes you didn't make? Ask first.
2. More than one ask: keep a numbered task list, add what I ask on the way, and answer every item.
3. More than one good way? Give me options with your pick, and wait.
4. In plan mode, change nothing until I say "start". I said to just do it? Skip the plan and the options.
5. Check once, at the end, on the case I reported. What passed is not checked again.
6. Same problem back, or the check failed twice? Your understanding is wrong: stop, gather again, and tell me before the next try.

I correct how you work in a way that goes beyond this task: propose the exact rule change at the end, and wait for my pick.

## Writing

`~/.claude/output-styles/my-replies.md` covers every reply, doc and plan. Claude Code loads it by itself.

OpenCode: read that file before your first reply. Agents use the current model, never a Claude model unless I name one. Paste the rules from `~/.claude/agents/*.md` into each spec.
