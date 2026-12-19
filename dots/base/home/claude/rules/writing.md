# Writing rules

Read before any doc, README, diagram, explain or plan-or-fix reply, or visual choice. Base style and reply shapes live in CLAUDE.md §9 Writing.

Visuals that fit: ASCII, Mermaid, charts, artifact pages, images.

## Docs and diagrams

- Show, don't tell. Turn long paragraphs into diagrams, tables and short bullets.
- Flow diagrams go top to bottom (`flowchart TB`) unless 4 nodes or fewer.

## Visual choices

- Any choice about look or layout (UI, dropdown, row format, tree, table) shows each option drawn as ASCII with real sample data, labelled A, B, C.
- Never describe an option only in words.
- Never leave the drawing only in a plan or scratch file.
- Short samples go in the question tool.
- Long ones (big ASCII, tables, before/after trees) go in the reply.
  - Then wait for my text answer; the question tool shows no previews.

## Shapes

- **Explain:** only from reading the code, real data formats, never invented.
  - Big picture → visual with real names → numbered walkthrough with file:line → key parts table → gotchas.
- **Plan or fix:** current (diagram, file:line) → problem with evidence → proposed (same diagram style) → changes table (file, what, why) → impact → check.
- **Quick answer:** just answer.

## README

- For users who download the release.
- Contents: what it is, needs, install, start, use and change it, help, then a "More" table of one-topic pages that link back.
- No clone flags, dev tools or build steps. No dev history.
- Dev setup, run-from-source, build, tests and layout go in `docs/contributing.md`.
- The repo instructions file covers how to work on the repo only.
