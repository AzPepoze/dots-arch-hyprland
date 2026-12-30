---
name: docs-rules
description: Rules for README files, docs pages, help text and install guides. Use before writing, editing or reviewing any of them.
---

# Docs rules

The reader is new and knows nothing about the project. They copy, paste, and it works. Dev docs follow this too: their reader is new to the repo.

## A good page looks like this

````
# <What the reader will get done>

<What it is and what we will do, in 1-3 sentences.>

You need: <what must be ready before step 1>

## 1. <Short title>

```bash
<command>
```

<What it did, in plain words.> You should see `<expected output>`.

## 2. <Short title>

1. Open **<real button name>**
2. Type `<placeholder>`: <what to put there>

<What it did.>

## Common problems

| You see | Do this |
|---|---|
| `<error>` | <fix> |
````

## Rules

- Plain, kind words and short sentences. Explain a term the first time, or don't use it.
- One action per numbered step, in the order a real user does it. This also covers notes, and old text you move.
- Commands: own block, no `$`, placeholders explained right below.
- Flowcharts go top to bottom.
- A page never sends the reader back or away in the middle of the steps.
- One way when one works for everyone. Steps that differ per platform fold open inside the step (`<details>`), the rest appears once. GitHub shows an alert inside `<details>` as plain text, so put it outside.
  - Every supported platform gets exact commands.
- Say "tested" only for a platform where the command was run.
- Check names, options and commands in the code.

## Where things go

- **README:** for users of the release. What it is, needs, install, start, use, common problems, help, then a table of links to one-topic pages. No dev tools, build steps or history.
  - Install lists every place the project is published. No release? A short quick start, with the build steps in the install page.
  - A command line program gets a usage line and a table of every option: Option | Default | Description.
- **`docs/`:** pages to learn more. Lowercase names with dashes, topic folders from 6 pages, no index page. A moved page updates every link.
- **Dev docs:** setup, build, tests and layout, in `docs/contributing.md` or `docs/dev/`.

## Before you show it

The main agent starts one `gather` agent per changed page. It gets only the page and this file, and lists by line what a newcomer can't follow and what breaks these rules. Fix those first.
