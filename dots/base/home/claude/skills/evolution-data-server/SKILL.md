---
name: evolution-data-server
description: Facts about Evolution Data Server (EDS, libecal, ECal/EDataServer through Python GObject introspection). Use when reading, syncing or refreshing calendars and tasks through EDS, or when a refresh seems to do nothing.
---

# Evolution Data Server

## Refresh from the server

- `ECal.Client.refresh_sync()` only starts a refresh. It returns before the data is there. Source: the `e_client_refresh_sync` doc in `/usr/share/gir-1.0/EDataServer-1.2.gir`.
- To know when it ends, watch an `ECalClientView`:
  1. `ok, view = client.get_view_sync("#t", None)`, connect `complete` and `progress`, then `view.start()`.
  2. Wait for `complete`, then call `refresh_sync`. Views that have not completed get no refresh messages.
  3. `progress` with a non-empty message = started. `progress` with an empty message after it = ended, also when it failed.
- The message is translated: never match its text.
- When the backend is offline, `refresh_sync` returns without an error and refreshes nothing. Check `client.is_online()`.
- Power saver mode and metered networks make it fail with an error.
- Source (3.62.2): `ecmb_refresh_sync` and `ecmb_refresh_internal_sync` in https://github.com/GNOME/evolution-data-server/blob/3.62.2/src/calendar/libedata-cal/e-cal-meta-backend.c, `ecb_notify_progress_cb` in `e-cal-backend.c`. The message order was checked with a trace on CalDAV and Google Tasks sources.

## Python bindings

- `ECal.Client.connect` is the class's own connect function, not the signal one. For client signals use `GObject.Object.connect(client, "backend-error", handler)`.
