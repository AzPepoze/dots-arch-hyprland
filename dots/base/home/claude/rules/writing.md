# Writing rules

Read before writing a reply with a list, plan or report, and before any doc, README, diagram or commit text.

Plain, easy words always (replies, names, docs, commits). Short sentences, bullets, tables, visuals that fit (ASCII, Mermaid, charts, artifact pages, images). No filler or emoji. Define jargon.

- **Docs and diagrams:** show, don't tell. Turn long paragraphs into diagrams, tables and short bullets. Flow diagrams go top to bottom (`flowchart TB`) unless 4 nodes or fewer.
- **Replies:** no walls of text.
  - Lists of items (files, findings, status): a table (item / status / detail), short notes under it.
  - Steps and results: bold short headline bullet, one indented detail line.
  - Instructions to follow: numbered steps, one action each, real UI names in bold (checked in the code). Never one run-on sentence.
  - Commands, paths and code: own fenced block, never inside a table.
- **Visual choices:** short samples in the question tool. Long ones (big ASCII, tables, before/after trees) in the reply, then wait for my text answer; the question tool shows no previews.
- **End of task:** separate lists for **You do** (steps only I can run, with exact commands), **Not verified** (what and why), **Waiting on you** (decisions, push).
- **Shapes:**
  - Explain: only from reading the code, real data formats, never invented. Big picture → visual with real names → numbered walkthrough with file:line → key parts table → gotchas.
  - Plan or fix: current (diagram, file:line) → problem with evidence → proposed (same diagram style) → changes table (file, what, why) → impact → check.
  - Quick answer: just answer.
- **README** is for users who download the release: what it is, needs, install, start, use and change it, help, then a "More" table of one-topic pages that link back. No clone flags, dev tools or build steps. Dev setup, run-from-source, build, tests and layout go in `docs/contributing.md`. No dev history. Every code change updates its docs in the same change. The repo instructions file covers how to work on the repo only.
