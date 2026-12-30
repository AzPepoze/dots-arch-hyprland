---
name: editing-prompts
description: Where a rule or fact belongs and how to edit instruction files, skills and agent files. Use when the user says "remember X", when saving a tool fact, or before editing CLAUDE.md, AGENTS.md, a SKILL.md or an agent file.
---

# Editing prompts

"I" and "me" are the user; "you" is the main agent.

## Where it goes

- **Repo-specific** → that repo's root `AGENTS.md`. Only a `CLAUDE.md` there → rename it to `AGENTS.md` as part of that edit. Never keep a `CLAUDE.md` copy or symlink next to it.
- **Global** → `~/.claude/CLAUDE.md`, kept repo-agnostic. Needed on nearly every task, a stop gate, or harmful if missed once.
- **How-to for one kind of work** → a workflow skill such as `planning` or `delegating`.
- **Tool or framework fact** → that tool's skill, if it passes the test in `CLAUDE.md` §10.
- Say what was saved and where.

## Editing

- Read the whole file first. Fit the rule where it belongs, never just append.
- **Replace before you add:** a new rule merges with or replaces an old one where it can. `CLAUDE.md` aims for about 200 lines.
- One home per rule; elsewhere only a pointer. A hard rule in §1 may repeat its key clause.
- **Always generic:** a rule from one incident is written as the general rule, or not at all. This covers new text and text you edit.
  - Name the kind of thing, never a list of the cases that came up. An example stays only when the rule is unclear without it.
  - Before you commit, reread each added line: it must still make sense for another project and another case.
- One rule per bullet; split long lines. Hard rules stay short.
- No stop gate lives only in a skill: a skill can fail to load.
- Wire the rule into the steps that use it; keep the style.
- Each proposal says: global or repo, which file and rule it merges into, any conflict. Skip one-off taste for a single file.
- Report per edit what changed and where, before/after for moved or merged rules.

## Skills

- Home: dots repo `dots/base/home/claude/skills/<name>/SKILL.md`. Link the file into `~/.claude/skills/<name>/`, never the folder: the dots loader links per file. On Windows, copy it instead (`CLAUDE.md` §7).
- Add to an existing skill that fits. A new one only when none fits and there are several facts that pass the test. Until then, tell me and don't save it.
- General only: no repo names, paths or project values.
- Proven only (read, searched or run), with its source URL or command.
- A fact turns out wrong or outdated → replace it. Never a second copy.
- `description` names the tool or work and when to use it, so it loads by itself.
- Commit and push in the dots repo; list it in the report.
- **Review:** when I ask for one, run `/skill-doctor`. Propose removing skills that are never loaded; never delete them on your own.
