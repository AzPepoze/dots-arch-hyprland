#!/usr/bin/env python3
"""Write the shortcuts in data/godot/shortcuts.json into the newest Godot editor settings."""

import json
import logging
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

# ============================
# Config
# ============================

SHORTCUTS_FILE = Path(__file__).resolve().parents[2] / "data" / "godot" / "shortcuts.json"
CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
SETTINGS_GLOB = "editor_settings-*.tres"
MODIFIERS = {"ctrl": "ctrl_pressed", "shift": "shift_pressed", "alt": "alt_pressed"}
# Godot's Key enum: F1 starts the special keys, printable keys use their ASCII code.
KEY_F1 = 4194332
ID_PREFIX = "InputEventKey_dots_"

log = logging.getLogger("godot-shortcuts")

# ============================
# Helpers
# ============================


def key_lines(combo):
    *modifiers, key = combo.split("+")
    lines = [f"{MODIFIERS[name.lower()]} = true" for name in modifiers]
    if re.fullmatch(r"F([1-9]|1[0-2])", key):
        code = KEY_F1 + int(key[1:]) - 1
    elif len(key) == 1 and key.isalnum():
        code = ord(key.upper())
    else:
        raise ValueError(f"unsupported key in '{combo}'")
    return lines + [f"keycode = {code}"]


def newest_settings():
    def version(path):
        return [int(part) for part in re.findall(r"\d+", path.stem)]

    files = (CONFIG_HOME / "godot").glob(SETTINGS_GLOB)
    return max(files, key=version, default=None)


def godot_is_running():
    return subprocess.run(["pgrep", "-x", "godot"], stdout=subprocess.DEVNULL).returncode == 0


def entry_pattern(action):
    return re.compile(r'\{\n"name": "%s",\n"shortcuts": \[(.*?)\]\n\}' % re.escape(action))


def is_bound(text, action, lines):
    entry = entry_pattern(action).search(text)
    ids = re.findall(r'SubResource\("([^"]+)"\)', entry.group(1)) if entry else []
    if len(ids) != 1:
        return False
    block = re.search(r'\[sub_resource [^\]]*id="%s"\]\n(.*?)\n\n' % re.escape(ids[0]), text, re.S)
    return bool(block) and sorted(block.group(1).split("\n")) == sorted(lines)


# ============================
# Main logic
# ============================


def bind(text, action, combo):
    lines = key_lines(combo)
    if is_bound(text, action, lines):
        return text
    number = 1
    while f'id="{ID_PREFIX}{number}"' in text:
        number += 1
    resource_id = f"{ID_PREFIX}{number}"
    block = "\n".join([f'[sub_resource type="InputEventKey" id="{resource_id}"]', *lines])
    entry = f'{{\n"name": "{action}",\n"shortcuts": [SubResource("{resource_id}")]\n}}'

    if entry_pattern(action).search(text):
        text = entry_pattern(action).sub(lambda _: entry, text)
    elif "\nshortcuts = []\n" in text:
        text = text.replace("\nshortcuts = []\n", f"\nshortcuts = [{entry}]\n")
    elif "\nshortcuts = [{\n" in text:
        text = text.replace("\nshortcuts = [{\n", f"\nshortcuts = [{entry}, {{\n")
    else:
        text = text.replace("\n[resource]\n", f"\n[resource]\nshortcuts = [{entry}]\n")
    return text.replace("\n[resource]\n", f"\n{block}\n\n[resource]\n")


# ============================
# Entry point
# ============================


def main():
    logging.basicConfig(format="%(asctime)s %(levelname)s [%(name)s] %(message)s", level="INFO")
    settings = newest_settings()
    if settings is None:
        log.info("no Godot editor settings yet, skipped")
        return 0
    if godot_is_running():
        log.warning("Godot is running and would overwrite the change: close it and run again")
        return 0

    old = settings.read_text()
    new = old
    for action, combo in json.loads(SHORTCUTS_FILE.read_text()).items():
        new = bind(new, action, combo)
    if new == old:
        log.info("shortcuts already set in %s", settings.name)
        return 0

    shutil.copy2(settings, f"{settings}.bak")
    settings.write_text(new)
    log.info("shortcuts written to %s", settings.name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
