---
name: scalar
description: Facts about the Scalar API reference viewer (@scalar/api-reference). Use when building or changing an OpenAPI docs page with Scalar - badges, sidebar, header rows, filtering, headless testing.
---

# Scalar API reference

Proven with 1.89.0 (bundle read and headless Chromium screenshots).

## Badges

- `x-badges: [{name, color, position}]` on an operation shows a badge on the page.
- The sidebar shows it only with the config option `showBadgesInSidebar: true` (default false).
- The sidebar badge is `span.sidebar-badge` inside the item's `button-label` div; style that to move it (e.g. flex with `margin-inline-start: auto`).

## Layout

- To add your own top row, set the CSS variable `--scalar-custom-header-height` and put a fixed row of that height at the top.
- Dark mode puts `dark-mode` on `body`.

## Sidebar

- Items of a group are rendered only after the group is opened, so hiding page elements cannot filter the whole list. Filter the OpenAPI document instead (this also narrows search).
