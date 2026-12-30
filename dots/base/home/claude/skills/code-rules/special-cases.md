# Special cases

Read only the part you need.

- **Logging:** a logger, not print: level, timestamp, category, thread-safe.
  - Color only on TTY stderr; honour NO_COLOR.
  - Category color = FNV-1a hash to a pastel hue.
- **Dark mode:** neutral grays only (Tailwind `neutral-*`), no blue tint (`gray`, `slate`, `zinc`).
  - Every surface gets a dark pair.
- **App prompts are generic:** prompts the product sends to its AI (not agent specs) state general rules that cover every case.
  - Never copy a test case or a bug report's words into them. Try a fix on new wording before calling it done.
- **Env example files** (`.env.example`):
  - Group keys by topic under section headers; sort the keys inside a group.
  - No header comment at the top of the file (no "copy to .env" note): the file starts with the first section.
  - In each group the main keys come first, then a blank line, then that group's optional keys, commented out. Never one optional block at the end of the file.
  - Each key line ends with a `#` comment saying what the key accepts (`# nvr | cam`, `# seconds`).
  - Check first that the loader ignores inline comments; if it does not, fix the loader.
