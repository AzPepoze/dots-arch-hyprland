---
name: dots-calendar
description: Read and change the user's Google Calendar events and Google Tasks from this dots repo (shell/scripts/calendar/eds_calendar.py over evolution-data-server). Use when asked about events, schedule, tasks or todos, or to add or complete them.
---

# Google Calendar and Tasks

The shell syncs Google Calendar and Google Tasks through GNOME Online Accounts and evolution-data-server. One script reads and writes them. Changes sync to the user's other devices.

## Rules

- **Read freely.** `events`, `tasks`, `sources`, `get-event` and `get-task` change nothing.
- **Check the item first.** `get-event` and `get-task` also print a `revision`. Pass it as `--expect <revision>` on the change: the write is refused if the item changed since you read it. Read it again and ask again.
- **Journal every change.** Pass `--journal <file>` (the shell uses `$XDG_STATE_HOME/quickshell/ai-undo.json`, or `~/.local/state/quickshell/ai-undo.json`) so `undo` can reverse it.
- **Undo** with `undo <journal file> <record id>`. It deletes an added item, puts back the old fields of a changed or completed item, and creates a deleted item again with a new uid. It refuses if the item was edited after the change, and keeps the record then.
- **Every write is read back.** A write reports `"verified": true` only after the item was read again and matched. `"online"` says whether the calendar is connected.
- **Options come after the arguments.** A title that equals an option name (for example `--dry-run`) is kept as a title.
- **Ask before every write.** `add-event`, `add-task`, `update-event`, `update-task`, `complete-task`, `delete-event` and `delete-task` change the user's real Google account. Show what you will send first (run it with `--dry-run`), then wait for a yes.
- **Never quote titles outside the chat.** Event and task titles are private: not in commits, logs, docs or issues.
- **Dates:** always use the full year. Check today with `date +%F`; never guess it.

## Commands

Run from the repo root. Output is JSON on stdout; an error is `{"error": "...", "kind": "..."}` with exit code 1. The error text says what failed and what to do: follow it before looking anywhere else. Skipped calendars are one line each on stderr, with exit code 0.

```
python3 -I shell/scripts/calendar/eds_calendar.py sources
python3 -I shell/scripts/calendar/eds_calendar.py sync
python3 -I shell/scripts/calendar/eds_calendar.py events <YYYY-MM-DD> <YYYY-MM-DD>
python3 -I shell/scripts/calendar/eds_calendar.py tasks
python3 -I shell/scripts/calendar/eds_calendar.py get-event <source_uid> <uid>
python3 -I shell/scripts/calendar/eds_calendar.py get-task <source_uid> <uid>
python3 -I shell/scripts/calendar/eds_calendar.py add-event <calendar name|default> <summary> <start ISO> <end ISO> [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py add-task <summary> [YYYY-MM-DD] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py update-event <source_uid> <uid> '<changes JSON>' [--expect <revision>] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py update-task <source_uid> <uid> '<changes JSON>' [--expect <revision>] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py complete-task <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py delete-event <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py delete-task <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py undo <journal file> <record id>
```

| Command | Output |
|---|---|
| `events` | `[{uid, source, summary, start, end, allDay}]`, sorted by start. All-day `end` is exclusive (an event on 24 Dec ends 25 Dec). |
| `tasks` | `[{uid, source_uid, list, summary, done, due}]`; `due` is null when unset. |
| `sources` | Calendars and task lists: name, kind, backend, writable. |
| `sync` | Asks Google for fresh data (up to 20 s for all sources): `{synced: [names], failed: [{name, error}]}`. Reads only; changes nothing. |

- Only Google sources are used: calendars with backend `caldav`, task lists with backend `gtasks`. Local ones are skipped.
- `default` for `add-event` picks the first writable Google calendar (holiday calendars are read-only).
- The `tasks` command takes about 5 s; `events` well under 1 s.

## Errors

| `kind` | Meaning | Do |
|---|---|---|
| `missing_package` | A package is not installed | Give the user the command in the message. Packages: `evolution-data-server`, `gnome-online-accounts`, `gnome-online-accounts-gtk`. They run `sudo`, not you. |
| `no_account` | No Google calendar or task list | Restart the service (below). Still failing: the user signs in with `gnome-online-accounts-gtk` and leaves **Calendar** on. There is no Tasks switch. |
| `other` | Anything else | Read the message. An unconfirmed write may have happened: list again before retrying. |

## Gotchas

- **Empty `sources`:** the Google account is not synced. Fix: `systemctl --user restart evolution-source-registry`. A running shell does this restart by itself after a sign-in, and retries after a package install, so only run it when the shell is not running. If still empty, the user must sign in (see `docs/quickshell.md`, "Google Calendar and Google Tasks").
- **Long events:** some events span weeks (registration or payment periods). They are real, not a parsing bug.
- **A hidden calendar** is one turned off in evolution-data-server; the script skips it on purpose.
