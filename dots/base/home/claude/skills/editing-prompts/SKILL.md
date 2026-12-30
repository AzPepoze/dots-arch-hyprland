---
name: editing-prompts
description: Where a rule or fact belongs and how to edit instruction files, skills and agent files. Use when the user says "remember X", when saving a tool fact, or before editing CLAUDE.md, AGENTS.md, a SKILL.md or an agent file.
---

# Editing prompts

"I" and "me" are the user; "you" is the main agent.

## Where it goes

| What | Where |
|---|---|
| Needed on almost every task, or harmful if missed once | `~/.claude/CLAUDE.md` |
| One kind of work | That skill, and only there |
| One repo | Its root `AGENTS.md`. Rename a `CLAUDE.md` there; never keep both |
| A tool or framework fact | That tool's skill |

- A tool fact is saved only if it cost real time, isn't easy to find in the docs, and is likely to come up again. It is proven, with its source.
- A repo fact is saved only if its files don't make it obvious. Never a structure map.
- A new skill only when none fits and several facts are waiting.

## How to write it

- Read the whole file first. Replace or merge an old rule before you add one: more rules means each is followed less.
- **Always generic:** name the kind of thing, never the cases that came up. It must make sense for another project.
- Say what to do, with a short why when it isn't obvious. Add an example only when the rule is unclear without it, with placeholders.
- One home per rule. A rule that must never be missed goes in `CLAUDE.md`: a skill can fail to load. Point to names, never section numbers.
- A fact that turned out wrong is replaced, never kept next to the new one.
- A rule broken twice although it was loaded: rewording won't fix it. Propose a hook or a new step instead.
- Limits, counting each demand: 60 on any message, 150 on a bug fix with its skills. `CLAUDE.md` stays under 100 lines.
- Show me what you want to change and wait for my pick, unless I asked for that edit.

## Where the files live

- Home: `dots/base/home/claude/` in the dots repo. Read its `AGENTS.md` before editing or committing there.
- Linux links each file into `~/.claude`; link a new file, never a folder. On Windows, copy it over after the push. On Linux, don't mention the Windows copy.
- Say what changed and where. I ask for a review: run `/skill-doctor`, and propose removals; never delete a skill yourself.
