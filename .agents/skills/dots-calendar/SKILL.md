---
name: dots-calendar
description: Read and change the user's Google Calendar events and Google Tasks from this dots repo (shell/scripts/calendar/eds_calendar.py over evolution-data-server). Use when asked about events, schedule, tasks or todos, or to add or complete them.
---

# Google Calendar and Tasks

The shell syncs Google Calendar and Google Tasks through GNOME Online Accounts and evolution-data-server. One script reads and writes them. Changes sync to the user's other devices.

## Rules

- **Read freely.** `events`, `tasks`, `sources`, `get-event` and `get-task` change nothing.
- **Ask before every write.** `add-event`, `add-task`, `update-event`, `update-task`, `complete-task`, `delete-event` and `delete-task` change the user's real Google account. Show what you will send first (run it with `--dry-run`), then wait for a yes.
- **Never quote titles outside the chat.** Event and task titles are private: not in commits, logs, docs or issues.
- **Dates:** always use the full year. Check today with `date +%F`; never guess it.

## Commands

Run from the repo root. Output is JSON on stdout; an error is `{"error": "..."}` with exit code 1.

```
python3 -I shell/scripts/calendar/eds_calendar.py sources
python3 -I shell/scripts/calendar/eds_calendar.py events <YYYY-MM-DD> <YYYY-MM-DD>
python3 -I shell/scripts/calendar/eds_calendar.py tasks
python3 -I shell/scripts/calendar/eds_calendar.py get-event <source_uid> <uid>
python3 -I shell/scripts/calendar/eds_calendar.py get-task <source_uid> <uid>
python3 -I shell/scripts/calendar/eds_calendar.py add-event <calendar name|default> <summary> <start ISO> <end ISO> [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py add-task <summary> [YYYY-MM-DD] [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py update-event <source_uid> <uid> '<changes JSON>' [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py update-task <source_uid> <uid> '<changes JSON>' [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py complete-task <source_uid> <uid> [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py delete-event <source_uid> <uid> [--dry-run]
python3 -I shell/scripts/calendar/eds_calendar.py delete-task <source_uid> <uid> [--dry-run]
```

| Command | Output |
|---|---|
| `events` | `[{uid, source, summary, start, end, allDay}]`, sorted by start. All-day `end` is exclusive (an event on 24 Dec ends 25 Dec). |
| `tasks` | `[{uid, source_uid, list, summary, done, due}]`; `due` is null when unset. |
| `sources` | Calendars and task lists: name, kind, backend, writable. |

- Only Google sources are used: calendars with backend `caldav`, task lists with backend `gtasks`. Local ones are skipped.
- `default` for `add-event` picks the first writable Google calendar (holiday calendars are read-only).
- The `tasks` command takes about 5 s; `events` well under 1 s.

## Gotchas

- **Empty `sources`:** the Google account is not synced. Fix: `systemctl --user restart evolution-source-registry`. If still empty, the user must sign in (see `docs/quickshell.md`, "Google Calendar and Google Tasks").
- **Long events:** some events span weeks (registration or payment periods). They are real, not a parsing bug.
- **A hidden calendar** is one turned off in evolution-data-server; the script skips it on purpose.
