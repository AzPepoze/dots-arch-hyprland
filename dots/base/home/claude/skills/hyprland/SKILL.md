---
name: hyprland
description: Facts about Hyprland layer rules and blur. Use when writing layer rules, or when a layer-shell panel flashes, or its blur snaps on or off while it fades.
---

# Hyprland

## Layer blur

- `ignore_alpha = X` skips blur for pixels at or below that alpha. A panel that fades its own opacity crosses the limit mid-fade, so blur snaps on (and off again when closing). It looks like a flash.
- Fix for such a panel: turn blur off for its namespace, after the general rule:

```lua
hl.layer_rule({ match = { namespace = "my:panel" }, blur = false })
```

- Seen on 0.57.2 with a slowed fade and one screenshot every 0.6 s, with and without the rule.
