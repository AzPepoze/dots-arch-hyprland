#!/usr/bin/env python3
"""Google calendar events and tasks through Evolution Data Server, printed as JSON."""
import datetime
import fcntl
import hashlib
import json
import os
import re
import signal
import sys
import tempfile
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path
from typing import NamedTuple

# ============================
# Config
# ============================
MISSING_PACKAGE_KIND = "missing_package"
NO_ACCOUNT_KIND = "no_account"
OTHER_KIND = "other"
DOCS_PATH = Path(__file__).resolve().parents[3] / "docs" / "quickshell.md"
SETUP_STEP = f'follow "Google Calendar and Google Tasks" in {DOCS_PATH}'
CHECK_ONLINE_FIX = "Check the account is online in GNOME Online Accounts, then try again"
REPAIR_JOURNAL_FIX = "Repair the file, or move it aside so a new journal is created"
CHECK_JOURNAL_FIX = "Check the journal file and its folder are readable and writable, then try again"
LIST_BEFORE_RETRY_FIX = "List the events or tasks before you retry"
UNEXPECTED_WHAT = "Calendar: the Evolution calendar call failed"
UNEXPECTED_FIX = "Run the command again. If it keeps failing, check the account is online in GNOME Online Accounts"
REPEATING_REFUSAL = "Repeating events cannot be changed here. Use Google Calendar to change it."
EXPECT_REFUSAL = "Calendar: the item changed since it was shown, so nothing was changed. Read it again and ask again."
UNCONFIRMED = "Calendar: the change could not be confirmed, so it may have happened. List the events or tasks again before you retry."
REFRESH_UNSUPPORTED = "Calendar: this Google source cannot be refreshed. Check the Google account in GNOME Online Accounts, then sync again."
REFRESH_NOT_STARTED = "Calendar: the Google refresh did not start. Check the account is online in GNOME Online Accounts, then sync again."
OFFLINE_ERROR = "Calendar: offline, the Google refresh was skipped. Connect to the internet, then sync again."
VIEW_NOT_OPENED = "Calendar: cannot watch the source for the refresh. Sync again; if it keeps failing, check the account in GNOME Online Accounts."
SYNC_TIMEOUT_ERROR = "Calendar: sync timed out. Check the account is online in GNOME Online Accounts, then sync again."
CONNECT_TIMEOUT_SECONDS = 5
SYNC_TIMEOUT_SECONDS = 20
# guint32 -1: read the local copy at once, without waiting for a connection
NO_CONNECT_WAIT = 0xFFFFFFFF
PRODID = "-//dots-arch-hyprland//eds_calendar//EN"
DRY_RUN_FLAG = "--dry-run"
JOURNAL_FLAG = "--journal"
EXPECT_FLAG = "--expect"
WRITE_OPTIONS = {DRY_RUN_FLAG, JOURNAL_FLAG}
CHANGE_OPTIONS = {DRY_RUN_FLAG, JOURNAL_FLAG, EXPECT_FLAG}
JOURNAL_LIMIT = 10
JOURNAL_LOCK_SUFFIX = ".lock"
REVISION_LENGTH = 16
EVENT_KIND = "event"
TASK_KIND = "task"
NOT_FOUND_DOMAIN = "e-cal-client-error-quark"
EVENT_CHANGE_TYPES = {"summary": str, "start": str, "end": str}
TASK_CHANGE_TYPES = {"summary": str, "due": str, "done": bool}
TIME_FIELDS = ("start", "end", "due")
DATE_ONLY = re.compile(r"\d{4}-\d{2}-\d{2}")
X_EVOLUTION_PREFIX = "X-EVOLUTION"


def exit_missing_package(error):
    message = (
        "Calendar: evolution-data-server is not installed. "
        "Run: sudo pacman -S --needed evolution-data-server gnome-online-accounts gnome-control-center. "
        f"Then {SETUP_STEP} (detail: {error})"
    )
    print(json.dumps({"error": message, "kind": MISSING_PACKAGE_KIND}, ensure_ascii=False))
    sys.exit(1)


try:
    import gi

    gi.require_version("ECal", "2.0")
    gi.require_version("EDataServer", "1.2")
    gi.require_version("ICalGLib", "4.0")
    from gi.repository import ECal, EDataServer, GLib, ICalGLib
except (ImportError, ValueError) as error:
    exit_missing_package(error)

CALENDAR_EXTENSION = EDataServer.SOURCE_EXTENSION_CALENDAR
TASK_EXTENSION = EDataServer.SOURCE_EXTENSION_TASK_LIST
GOOGLE_BACKENDS = {CALENDAR_EXTENSION: "caldav", TASK_EXTENSION: "gtasks"}
SOURCE_NOUNS = {CALENDAR_EXTENSION: "calendar", TASK_EXTENSION: "task list"}
SYNC_CLIENT_TYPES = [(CALENDAR_EXTENSION, ECal.ClientSourceType.EVENTS), (TASK_EXTENSION, ECal.ClientSourceType.TASKS)]
DEFAULT_STATUS = {EVENT_KIND: ICalGLib.PropertyStatus.CONFIRMED, TASK_KIND: ICalGLib.PropertyStatus.NEEDSACTION}
RESTORED_PROPERTIES = [
    ICalGLib.PropertyKind.SUMMARY_PROPERTY,
    ICalGLib.PropertyKind.DTSTART_PROPERTY,
    ICalGLib.PropertyKind.DTEND_PROPERTY,
    ICalGLib.PropertyKind.DUE_PROPERTY,
    ICalGLib.PropertyKind.STATUS_PROPERTY,
    ICalGLib.PropertyKind.COMPLETED_PROPERTY,
    ICalGLib.PropertyKind.PERCENTCOMPLETE_PROPERTY,
]

# ============================
# Types
# ============================
class CalendarError(Exception):
    def __init__(self, message, kind=OTHER_KIND):
        super().__init__(message)
        self.kind = kind


class UsageError(CalendarError):
    pass


class JournalLockTimeout(Exception):
    pass


class Options(NamedTuple):
    dry_run: bool
    journal: str | None
    expect: str | None


class Target(NamedTuple):
    kind: str
    source: object
    client: object
    uid: str
    comp: object


class Change(NamedTuple):
    action: str
    changed: dict
    extra: dict


class SyncRun:
    def __init__(self, source):
        self.name = source.get_display_name()
        self.client = None
        self.view = None
        self.error = None
        self.refresh_started = False
        self.refreshing = False
        self.ended = False

    @property
    def finished(self):
        return self.error is not None or self.ended

    def begin(self, on_done):
        if not self.client.check_refresh_supported():
            raise CalendarError(REFRESH_UNSUPPORTED)
        ok, self.view = self.client.get_view_sync("#t", None)
        if not ok:
            raise CalendarError(VIEW_NOT_OPENED)
        self.view.connect("complete", self.on_complete, on_done)
        self.view.connect("progress", self.on_progress, on_done)
        self.view.start()

    def on_complete(self, _view, error, on_done):
        self.run_guarded(on_done, lambda: self.start_refresh(error))

    def start_refresh(self, error):
        if error is not None:
            raise failure("Calendar: the Google refresh failed", CHECK_ONLINE_FIX, str(error))
        if self.refresh_started:
            return
        self.refresh_started = True
        if not self.client.refresh_sync(None):
            raise CalendarError(REFRESH_NOT_STARTED)
        self.check_online()

    # Views report refresh messages only after their initial load completed.
    def on_progress(self, _view, _percent, message, on_done):
        self.run_guarded(on_done, lambda: self.handle_progress(message))

    # An empty message after a refresh message is the refresh end.
    def handle_progress(self, message):
        if not self.refresh_started:
            return
        if message:
            self.refreshing = True
        elif self.refreshing:
            self.check_online()
            self.ended = True

    # EDS skips the refresh silently when offline.
    def check_online(self):
        if not self.client.is_online():
            raise CalendarError(OFFLINE_ERROR)

    def run_guarded(self, on_done, step):
        if self.finished:
            return
        try:
            step()
        except Exception as error:
            self.error = error_message(error)
        on_done()

    def stop(self):
        if self.view is None:
            return
        try:
            self.view.stop()
        except GLib.Error:
            return


# ============================
# Helpers
# ============================
def emit(payload):
    print(json.dumps(payload, ensure_ascii=False))


def warn(message):
    print(message, file=sys.stderr)


def failure_text(what, fix, detail=None):
    text = f"{what}. {fix}."
    if detail is None:
        return text
    return f"{text} (detail: {detail})"


def failure(what, fix, detail=None, kind=OTHER_KIND):
    return CalendarError(failure_text(what, fix, detail), kind)


def error_message(error):
    if isinstance(error, CalendarError):
        return str(error)
    return failure_text(UNEXPECTED_WHAT, UNEXPECTED_FIX, str(error))


def error_kind(error):
    if isinstance(error, CalendarError):
        return error.kind
    return OTHER_KIND


def fail(message):
    raise UsageError(message)


def parse_day(text):
    try:
        return datetime.date.fromisoformat(text)
    except ValueError:
        fail(f"not a YYYY-MM-DD date: {text}")


def parse_moment(text):
    try:
        moment = datetime.datetime.fromisoformat(text)
    except ValueError:
        fail(f"not an ISO date-time: {text}")
    if moment.tzinfo is None:
        moment = moment.astimezone()
    return moment


def parse_span(start_text, end_text):
    start = parse_moment(start_text)
    end = parse_moment(end_text)
    if end <= start:
        fail("end must be after start")
    return start, end


def parse_changes(text, change_types):
    try:
        changes = json.loads(text)
    except ValueError:
        fail("changes must be a JSON object")
    if not isinstance(changes, dict) or not changes:
        fail(f"changes must be a non-empty JSON object with keys: {', '.join(change_types)}")
    for key, value in changes.items():
        if key not in change_types:
            fail(f"unknown change: {key}")
        if not isinstance(value, change_types[key]):
            fail(f"wrong type for {key}")
    if "summary" in changes and not changes["summary"].strip():
        raise failure("Calendar: the new title is empty, so nothing was changed", "Give a title and try again")
    return changes


def require_title(summary, noun):
    if not summary.strip():
        raise failure(f"Calendar: the {noun} title is empty, so nothing was added", f"Give the {noun} a title and try again")


def day_epoch(day, end_of_day):
    clock = datetime.time(23, 59, 59) if end_of_day else datetime.time(0, 0, 0)
    moment = datetime.datetime.combine(day, clock, tzinfo=datetime.timezone.utc)
    return int(moment.timestamp())


def epoch_to_iso(epoch, all_day):
    moment = datetime.datetime.fromtimestamp(epoch, datetime.timezone.utc).astimezone()
    if all_day:
        return moment.date().isoformat()
    return moment.isoformat()


def ics_utc(moment):
    return moment.astimezone(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def escape_ics_text(text):
    escaped = text.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,")
    return escaped.replace("\n", "\\n")


def calendar_ics(component_lines):
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", f"PRODID:{PRODID}", *component_lines, "END:VCALENDAR"]
    return "\r\n".join(lines) + "\r\n"


def summary_text(comp):
    summary = comp.get_summary()
    if summary is None or summary.get_value() is None:
        return ""
    return summary.get_value()


def registry():
    return EDataServer.SourceRegistry.new_sync(None)


def wrap_component(icomp):
    comp = ECal.Component.new()
    comp.set_icalcomponent(icomp)
    return comp


def is_not_found(error):
    return error.domain == NOT_FOUND_DOMAIN and error.code == ECal.ClientError.OBJECT_NOT_FOUND


def find_component(client, uid):
    try:
        ok, icomp = client.get_object_sync(uid, None, None)
    except GLib.Error as error:
        if is_not_found(error):
            return None
        raise
    if not ok:
        return None
    return wrap_component(icomp)


def read_component(client, uid, kind):
    comp = find_component(client, uid)
    if comp is None:
        raise failure(f"Calendar: no {kind} with uid {uid} was found in the Google source", f"List the {kind}s again and use a current uid from that list")
    return comp


def component_time_iso(client, comp_datetime):
    if comp_datetime is None or comp_datetime.get_value() is None:
        return None
    value = comp_datetime.get_value()
    if value.is_date():
        return f"{value.get_year():04d}-{value.get_month():02d}-{value.get_day():02d}"
    zone = None
    tzid = comp_datetime.get_tzid()
    if tzid:
        ok, zone = client.get_timezone_sync(tzid, None)
        if not ok:
            raise failure(f"Calendar: the time zone {tzid} of an item could not be read", CHECK_ONLINE_FIX)
    return epoch_to_iso(value.as_timet_with_zone(zone), False)


def icalendar_text(comp):
    return comp.get_icalcomponent().as_ical_string()


def component_from_text(text):
    icomp = ICalGLib.Component.new_from_string(text)
    first = icomp.get_first_component(ICalGLib.ComponentKind.ANY_COMPONENT)
    return first.clone() if first is not None else icomp


# ============================
# Sources
# ============================
def backend_of(source, extension):
    return source.get_extension(extension).get_backend_name()


def google_sources(extension):
    backend = GOOGLE_BACKENDS[extension]
    return [
        source for source in registry().list_sources(extension)
        if source.get_enabled() and backend_of(source, extension) == backend
    ]


def no_account_error(extension):
    what = f"Calendar: no enabled Google {SOURCE_NOUNS[extension]} is connected"
    return failure(what, f"Connect a Google account in GNOME Settings > Online Accounts, then {SETUP_STEP}", kind=NO_ACCOUNT_KIND)


def connect_failure(source, detail):
    return failure(f"Calendar: could not connect to Google source {source.get_display_name()}", CHECK_ONLINE_FIX, detail)


def connect_client(source, client_type, wait_seconds):
    try:
        client = ECal.Client.connect_sync(source, client_type, wait_seconds, None)
    except GLib.Error as error:
        raise connect_failure(source, error.message)
    if client is None:
        raise connect_failure(source, None)
    return client


def open_client(source, client_type):
    return connect_client(source, client_type, CONNECT_TIMEOUT_SECONDS)


def open_readable_client(source, client_type):
    try:
        return connect_client(source, client_type, NO_CONNECT_WAIT)
    except CalendarError as error:
        warn(str(error))
        return None


def find_source_by_name(extension, name, client_type):
    for source in google_sources(extension):
        if source.get_display_name() == name:
            return source, open_client(source, client_type)
    raise failure(f"Calendar: no Google {SOURCE_NOUNS[extension]} named {name}", "Run sources to list the names, then use one of them or default")


def google_source_by_uid(extension, source_uid):
    google_uids = {source.get_uid() for source in google_sources(extension)}
    if source_uid not in google_uids:
        raise failure(f"Calendar: no Google source with uid {source_uid}", "Run sources to get a current source_uid, then try again")
    return registry().ref_source(source_uid)


def find_source_by_uid(extension, source_uid, client_type):
    source = google_source_by_uid(extension, source_uid)
    return source, open_client(source, client_type)


def find_readable_source_by_uid(extension, source_uid, client_type):
    source = google_source_by_uid(extension, source_uid)
    client = open_readable_client(source, client_type)
    if client is None:
        raise connect_failure(source, None)
    return source, client


def pick_writable_source(extension, client_type):
    for source in google_sources(extension):
        client = open_client(source, client_type)
        if source.get_writable() and not client.is_readonly():
            return source, client
    raise failure(f"Calendar: no writable Google {SOURCE_NOUNS[extension]} is available", "Check in GNOME Online Accounts that the Google account allows changes, then try again")


def source_rows():
    rows = []
    for extension, kind in ((CALENDAR_EXTENSION, "calendar"), (TASK_EXTENSION, "task")):
        for source in google_sources(extension):
            rows.append({
                "name": source.get_display_name(),
                "kind": kind,
                "backend": GOOGLE_BACKENDS[extension],
                "writable": bool(source.get_writable()),
            })
    return rows


# ============================
# Reads
# ============================
def read_components(client, sexp):
    ok, comps = client.get_object_list_as_comps_sync(sexp, None)
    if not ok:
        raise failure("Calendar: the items of a Google source could not be listed", CHECK_ONLINE_FIX)
    return comps


# Each source takes over a second to open, so all are read at the same time.
def read_all_sources(extension, read_source):
    sources = google_sources(extension)
    if not sources:
        raise no_account_error(extension)
    with ThreadPoolExecutor(max_workers=len(sources)) as pool:
        rows_by_source = list(pool.map(read_source, sources))
    readable = [rows for rows in rows_by_source if rows is not None]
    if not readable:
        raise failure(f"Calendar: no Google {SOURCE_NOUNS[extension]} could be read", CHECK_ONLINE_FIX)
    return [row for rows in readable for row in rows]


def repeats(comp):
    return bool(comp.has_recurrences() or comp.is_instance())


def refuse_repeating(comp):
    if repeats(comp):
        raise CalendarError(REPEATING_REFUSAL)


def is_all_day(comp):
    start = comp.get_dtstart()
    return start is not None and start.get_value() is not None and start.get_value().is_date()


def read_event_instances(client, source, start_day, end_day):
    start_text = f"{start_day:%Y%m%d}T000000Z"
    end_text = f"{end_day:%Y%m%d}T235959Z"
    sexp = f'(occur-in-time-range? (make-time "{start_text}") (make-time "{end_text}"))'
    comps_by_uid = {comp.get_uid(): comp for comp in read_components(client, sexp)}
    instances = []

    def keep_instance(comp, start, end, *_extra):
        uid = comp.get_uid()
        if uid in comps_by_uid:
            instances.append(event_instance(source, comps_by_uid[uid], start, end))
        return True

    client.generate_instances_sync(day_epoch(start_day, False), day_epoch(end_day, True), None, keep_instance, None)
    return instances


def event_instance(source, comp, start, end):
    all_day = start.is_date()
    row = {
        "uid": comp.get_uid(),
        "source_uid": source.get_uid(),
        "source": source.get_display_name(),
        "summary": summary_text(comp),
        "start": epoch_to_iso(start.as_timet(), all_day),
        "end": epoch_to_iso(end.as_timet(), all_day),
        "allDay": all_day,
        "repeats": repeats(comp),
    }
    return (start.as_timet(), row)


def read_source_events(source, start_day, end_day):
    client = open_readable_client(source, ECal.ClientSourceType.EVENTS)
    if client is None:
        return None
    return read_event_instances(client, source, start_day, end_day)


def read_events(start_day, end_day):
    instances = read_all_sources(CALENDAR_EXTENSION, lambda source: read_source_events(source, start_day, end_day))
    instances.sort(key=lambda instance: instance[0])
    return [row for _start, row in instances]


def event_detail(source, client, comp):
    return {
        "uid": comp.get_uid(),
        "source_uid": source.get_uid(),
        "source": source.get_display_name(),
        "summary": summary_text(comp),
        "start": component_time_iso(client, comp.get_dtstart()),
        "end": component_time_iso(client, comp.get_dtend()),
        "allDay": is_all_day(comp),
        "repeats": repeats(comp),
    }


def task_row(source, client, comp):
    return {
        "uid": comp.get_uid(),
        "source_uid": source.get_uid(),
        "list": source.get_display_name(),
        "summary": summary_text(comp),
        "done": comp.get_status() == ICalGLib.PropertyStatus.COMPLETED,
        "due": component_time_iso(client, comp.get_due()),
    }


def read_source_tasks(source):
    client = open_readable_client(source, ECal.ClientSourceType.TASKS)
    if client is None:
        return None
    return [task_row(source, client, comp) for comp in read_components(client, "#t")]


def read_tasks():
    return read_all_sources(TASK_EXTENSION, read_source_tasks)


def get_event(source_uid, uid):
    source, client = find_readable_source_by_uid(CALENDAR_EXTENSION, source_uid, ECal.ClientSourceType.EVENTS)
    comp = read_component(client, uid, EVENT_KIND)
    return {**event_detail(source, client, comp), "revision": item_revision(EVENT_KIND, comp, client)}


def get_task(source_uid, uid):
    source, client = find_readable_source_by_uid(TASK_EXTENSION, source_uid, ECal.ClientSourceType.TASKS)
    comp = read_component(client, uid, TASK_KIND)
    return {**task_row(source, client, comp), "revision": item_revision(TASK_KIND, comp, client)}


# ============================
# Sync
# ============================
def sync_targets():
    return [(source, client_type) for extension, client_type in SYNC_CLIENT_TYPES for source in google_sources(extension)]


def open_sync_run(target):
    source, client_type = target
    run = SyncRun(source)
    try:
        run.client = open_client(source, client_type)
    except Exception as error:
        run.error = error_message(error)
    return run


def open_sync_runs(targets):
    with ThreadPoolExecutor(max_workers=max(1, len(targets))) as pool:
        return list(pool.map(open_sync_run, targets))


def begin_runs(runs, on_done):
    for run in runs:
        if run.error is not None:
            continue
        try:
            run.begin(on_done)
        except Exception as error:
            run.error = error_message(error)


def quit_when_all_finished(loop, runs):
    if all(run.finished for run in runs):
        loop.quit()


def wait_for_runs(loop, runs, deadline):
    if all(run.finished for run in runs):
        return
    remaining_ms = max(0, round((deadline - time.monotonic()) * 1000))
    GLib.timeout_add(remaining_ms, loop.quit)
    loop.run()


def mark_timed_out(runs):
    for run in runs:
        if not run.finished:
            run.error = SYNC_TIMEOUT_ERROR


def stop_runs(runs):
    for run in runs:
        run.stop()


def sync_result(runs):
    synced = [run.name for run in runs if run.error is None]
    failed = [{"name": run.name, "error": run.error} for run in runs if run.error is not None]
    return {"synced": synced, "failed": failed}


# Starts a Google refresh for every source at once, then waits until each one reports its end or the time is up.
def sync_google_sources():
    deadline = time.monotonic() + SYNC_TIMEOUT_SECONDS
    runs = open_sync_runs(sync_targets())
    loop = GLib.MainLoop()
    begin_runs(runs, lambda: quit_when_all_finished(loop, runs))
    wait_for_runs(loop, runs, deadline)
    mark_timed_out(runs)
    stop_runs(runs)
    return sync_result(runs)


# ============================
# Revisions
# ============================
def description_texts(comp):
    texts = [text.get_value() or "" for text in comp.get_descriptions()]
    return [text for text in texts if text]


# The server fills in a default status, so a missing one counts as that default.
def revision_status(kind, comp):
    status = comp.get_status()
    if status != ICalGLib.PropertyStatus.NONE:
        return int(status)
    return int(DEFAULT_STATUS[kind])


def revision_location(comp):
    return comp.get_location() or None


def recurrence_texts(comp):
    return [prop.get_value_as_string() for prop in comp.get_rrule_properties()]


def item_fields(kind, comp, client):
    fields = {"summary": summary_text(comp)}
    if kind == EVENT_KIND:
        fields["start"] = component_time_iso(client, comp.get_dtstart())
        fields["end"] = component_time_iso(client, comp.get_dtend())
        return fields
    fields["due"] = component_time_iso(client, comp.get_due())
    fields["done"] = comp.get_status() == ICalGLib.PropertyStatus.COMPLETED
    return fields


def item_revision(kind, comp, client):
    meaning = {
        **item_fields(kind, comp, client),
        "status": revision_status(kind, comp),
        "description": description_texts(comp),
        "location": revision_location(comp),
        "recurrence": recurrence_texts(comp),
    }
    digest = hashlib.sha256(json.dumps(meaning, sort_keys=True).encode("utf-8")).hexdigest()
    return digest[:REVISION_LENGTH]


def same_moment(expected, actual):
    if DATE_ONLY.fullmatch(expected) or DATE_ONLY.fullmatch(actual):
        return expected == actual
    return datetime.datetime.fromisoformat(expected).timestamp() == datetime.datetime.fromisoformat(actual).timestamp()


def same_value(key, expected, actual):
    if key not in TIME_FIELDS or expected is None or actual is None:
        return expected == actual
    return same_moment(expected, actual)


def same_fields(expected, actual):
    return all(same_value(key, value, actual.get(key)) for key, value in expected.items())


# ============================
# Journal
# ============================
def journal_failure(path, problem, fix, detail=None):
    return failure(f"Calendar: the undo journal {path} {problem}", fix, detail)


@contextmanager
def journal_lock(path):
    lock_fd = open_journal_lock(path)
    try:
        lock_journal(lock_fd, path)
        read_journal(path)
        yield
    finally:
        os.close(lock_fd)


def open_journal_lock(path):
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        if os.path.exists(path) and not os.access(path, os.W_OK):
            raise journal_failure(path, "is not writable", "Make it writable for your user, or pass another journal path")
        return os.open(path + JOURNAL_LOCK_SUFFIX, os.O_RDWR | os.O_CREAT, 0o600)
    except OSError as error:
        raise journal_failure(path, "cannot be opened", CHECK_JOURNAL_FIX, error.strerror)


def stop_waiting_for_lock(_signum, _frame):
    raise JournalLockTimeout()


# The alarm interrupts a blocked flock, so a lock held by another change cannot hang the command.
def lock_journal(lock_fd, path):
    signal.signal(signal.SIGALRM, stop_waiting_for_lock)
    signal.alarm(SYNC_TIMEOUT_SECONDS)
    try:
        fcntl.flock(lock_fd, fcntl.LOCK_EX)
    except JournalLockTimeout:
        raise journal_failure(path, f"is still locked by another change after {SYNC_TIMEOUT_SECONDS} seconds", "Wait a moment, then try again")
    finally:
        signal.alarm(0)


def read_journal(path):
    try:
        with open(path, encoding="utf-8") as handle:
            records = json.load(handle)
    except FileNotFoundError:
        return []
    except ValueError:
        raise journal_failure(path, "is not valid JSON", REPAIR_JOURNAL_FIX)
    except OSError as error:
        raise journal_failure(path, "cannot be read", CHECK_JOURNAL_FIX, error.strerror)
    if not isinstance(records, list):
        raise journal_failure(path, "is not a list", REPAIR_JOURNAL_FIX)
    return records


def write_journal(path, records):
    try:
        fd, temp_path = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".ai-undo-")
    except OSError as error:
        raise journal_failure(path, "cannot be written", CHECK_JOURNAL_FIX, error.strerror)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(records[-JOURNAL_LIMIT:], handle)
        os.replace(temp_path, path)
    except OSError as error:
        os.unlink(temp_path)
        raise journal_failure(path, "cannot be written", CHECK_JOURNAL_FIX, error.strerror)
    except BaseException:
        os.unlink(temp_path)
        raise


@contextmanager
def write_session(options):
    if options.dry_run or options.journal is None:
        yield
        return
    with journal_lock(options.journal):
        yield


@contextmanager
def after_write(journal):
    try:
        yield
    except CalendarError as error:
        raise failure(f"Calendar: the change may have been made, but the undo journal {journal} could not be updated", LIST_BEFORE_RETRY_FIX, str(error))


def record_revision(target, after):
    if after is None:
        return None
    return item_revision(target.kind, after, target.client)


def append_record(journal, action, target, summary, before, after):
    if journal is None:
        return
    record = {
        "id": str(uuid.uuid4()),
        "time": int(time.time() * 1000),
        "action": action,
        "kind": target.kind,
        "source_uid": target.source.get_uid(),
        "uid": target.uid,
        "summary": summary,
        "before": before,
        "revision": record_revision(target, after),
    }
    with after_write(journal):
        records = read_journal(journal)
        records.append(record)
        write_journal(journal, records)


def find_record(records, record_id):
    for record in records:
        if record["id"] == record_id:
            return record
    raise failure(f"Calendar: no undo record with id {record_id}", "The change was already undone, or the journal was cleared. Check the journal file and use a record id from it")


# ============================
# Confirmed writes
# ============================
def confirmed(client, payload):
    return {**payload, "verified": True, "online": client.is_online()}


def read_after_write(client, uid):
    try:
        return find_component(client, uid)
    except GLib.Error:
        raise CalendarError(UNCONFIRMED)


def verify_item(kind, client, uid, expected):
    comp = read_after_write(client, uid)
    if comp is None or not same_fields(expected, item_fields(kind, comp, client)):
        raise CalendarError(UNCONFIRMED)
    return comp


def verify_removed(client, uid):
    if read_after_write(client, uid) is not None:
        raise CalendarError(UNCONFIRMED)


def check_expected(target, expect):
    if expect is None:
        return
    if item_revision(target.kind, target.comp, target.client) != expect:
        raise CalendarError(EXPECT_REFUSAL)


def ensure_writable(client):
    if client.is_readonly():
        raise failure("Calendar: the Google source is read-only, so nothing was changed", "Change the item in Google Calendar or Google Tasks, or use a writable source")


def write_modify(target):
    ensure_writable(target.client)
    target.client.modify_object_sync(target.comp.get_icalcomponent(), ECal.ObjModType.THIS, ECal.OperationFlags.NONE, None)


def remove_from_calendar(target):
    ensure_writable(target.client)
    target.client.remove_object_sync(target.uid, None, ECal.ObjModType.THIS, ECal.OperationFlags.NONE, None)


def create_component(client, icomp):
    ok, uid = client.create_object_sync(icomp, ECal.OperationFlags.NONE, None)
    if not ok:
        raise failure("Calendar: the item could not be created in the Google source, so nothing was added", CHECK_ONLINE_FIX)
    return uid


def add_item(kind, source, client, ical_text, expected, summary, options):
    uid = create_component(client, component_from_text(ical_text))
    after = verify_item(kind, client, uid, expected)
    append_record(options.journal, "add", Target(kind, source, client, uid, after), summary, None, after)
    return confirmed(client, {"uid": uid})


def change_item(target, options, change, apply):
    before_fields = item_fields(target.kind, target.comp, target.client)
    before_text = icalendar_text(target.comp)
    check_expected(target, options.expect)
    apply(target.comp)
    if options.dry_run:
        return {"dry_run": change.action, "uid": target.uid, "changes": change.changed}
    write_modify(target)
    expected = {**before_fields, **change.changed}
    after = verify_item(target.kind, target.client, target.uid, expected)
    append_record(options.journal, change.action, target, expected["summary"], before_text, after)
    return confirmed(target.client, {"uid": target.uid, **change.extra})


def delete_item(target, options):
    before_fields = item_fields(target.kind, target.comp, target.client)
    before_text = icalendar_text(target.comp)
    check_expected(target, options.expect)
    if options.dry_run:
        return {"dry_run": "delete", "uid": target.uid}
    remove_from_calendar(target)
    verify_removed(target.client, target.uid)
    append_record(options.journal, "delete", target, before_fields["summary"], before_text, None)
    return confirmed(target.client, {"deleted": target.uid})


# ============================
# Events
# ============================
def utc_datetime(moment):
    value = ICalGLib.Time.new_from_timet_with_zone(int(moment.timestamp()), False, ICalGLib.Timezone.get_utc_timezone())
    return ECal.ComponentDateTime.new(value, "UTC")


def event_changed(changes):
    if ("start" in changes) != ("end" in changes):
        fail("start and end must be given together")
    changed = {}
    if "summary" in changes:
        changed["summary"] = changes["summary"]
    if "start" in changes:
        start, end = parse_span(changes["start"], changes["end"])
        changed["start"] = start.isoformat()
        changed["end"] = end.isoformat()
    return changed


def apply_event_changes(comp, changed):
    if "summary" in changed:
        comp.set_summary(ECal.ComponentText.new(changed["summary"], None))
    if "start" in changed:
        comp.set_dtstart(utc_datetime(parse_moment(changed["start"])))
        comp.set_dtend(utc_datetime(parse_moment(changed["end"])))


def event_ics(uid, summary, start, end):
    stamp = ics_utc(datetime.datetime.now(datetime.timezone.utc))
    return calendar_ics([
        "BEGIN:VEVENT",
        f"UID:{uid}",
        f"DTSTAMP:{stamp}",
        f"SUMMARY:{escape_ics_text(summary)}",
        f"DTSTART:{ics_utc(start)}",
        f"DTEND:{ics_utc(end)}",
        "END:VEVENT",
    ])


def event_target(source_uid, uid):
    source, client = find_source_by_uid(CALENDAR_EXTENSION, source_uid, ECal.ClientSourceType.EVENTS)
    comp = read_component(client, uid, EVENT_KIND)
    refuse_repeating(comp)
    return Target(EVENT_KIND, source, client, uid, comp)


def add_event(source_name, summary, start_text, end_text, options):
    start, end = parse_span(start_text, end_text)
    require_title(summary, "event")
    ical_text = event_ics(str(uuid.uuid4()), summary, start, end)
    with write_session(options):
        if source_name == "default":
            source, client = pick_writable_source(CALENDAR_EXTENSION, ECal.ClientSourceType.EVENTS)
        else:
            source, client = find_source_by_name(CALENDAR_EXTENSION, source_name, ECal.ClientSourceType.EVENTS)
        if options.dry_run:
            return {"dry_run": ical_text}
        expected = {"summary": summary, "start": start.isoformat(), "end": end.isoformat()}
        return add_item(EVENT_KIND, source, client, ical_text, expected, summary, options)


def update_event(source_uid, uid, changes_text, options):
    changed = event_changed(parse_changes(changes_text, EVENT_CHANGE_TYPES))
    with write_session(options):
        target = event_target(source_uid, uid)
        change = Change("update", changed, {"updated": True})
        return change_item(target, options, change, lambda comp: apply_event_changes(comp, changed))


def delete_event(source_uid, uid, options):
    with write_session(options):
        return delete_item(event_target(source_uid, uid), options)


# ============================
# Tasks
# ============================
def due_datetime(day_text):
    if day_text is None:
        return None
    value = ICalGLib.Time.new_from_string(day_text.replace("-", ""))
    return ECal.ComponentDateTime.new(value, None)


def remove_property_kind(icomp, kind):
    prop = icomp.get_first_property(kind)
    if prop is not None:
        icomp.remove_property(prop)


def set_task_done(comp, done):
    if done:
        comp.set_status(ICalGLib.PropertyStatus.COMPLETED)
        comp.set_completed(ICalGLib.Time.new_current_with_zone(ICalGLib.Timezone.get_utc_timezone()))
    else:
        comp.set_status(ICalGLib.PropertyStatus.NEEDSACTION)
        comp.set_completed(None)
        remove_property_kind(comp.get_icalcomponent(), ICalGLib.PropertyKind.PERCENTCOMPLETE_PROPERTY)


def task_changed(changes):
    changed = {}
    if "summary" in changes:
        changed["summary"] = changes["summary"]
    if "due" in changes:
        changed["due"] = parse_day(changes["due"]).isoformat() if changes["due"] else None
    if "done" in changes:
        changed["done"] = changes["done"]
    return changed


def apply_task_changes(comp, changed):
    if "summary" in changed:
        comp.set_summary(ECal.ComponentText.new(changed["summary"], None))
    if "due" in changed:
        comp.set_due(due_datetime(changed["due"]))
    if "done" in changed:
        set_task_done(comp, changed["done"])


def task_ics(uid, summary, due):
    stamp = ics_utc(datetime.datetime.now(datetime.timezone.utc))
    due_lines = [f"DUE;VALUE=DATE:{due:%Y%m%d}"] if due else []
    return calendar_ics([
        "BEGIN:VTODO",
        f"UID:{uid}",
        f"DTSTAMP:{stamp}",
        f"SUMMARY:{escape_ics_text(summary)}",
        "STATUS:NEEDS-ACTION",
        *due_lines,
        "END:VTODO",
    ])


def task_target(source_uid, uid):
    source, client = find_source_by_uid(TASK_EXTENSION, source_uid, ECal.ClientSourceType.TASKS)
    return Target(TASK_KIND, source, client, uid, read_component(client, uid, TASK_KIND))


def add_task(summary, due_text, options):
    due = parse_day(due_text) if due_text else None
    require_title(summary, "task")
    ical_text = task_ics(str(uuid.uuid4()), summary, due)
    with write_session(options):
        source, client = pick_writable_source(TASK_EXTENSION, ECal.ClientSourceType.TASKS)
        if options.dry_run:
            return {"dry_run": ical_text}
        expected = {"summary": summary, "due": due.isoformat() if due else None, "done": False}
        return add_item(TASK_KIND, source, client, ical_text, expected, summary, options)


def update_task(source_uid, uid, changes_text, options):
    changed = task_changed(parse_changes(changes_text, TASK_CHANGE_TYPES))
    with write_session(options):
        target = task_target(source_uid, uid)
        change = Change("update", changed, {"updated": True})
        return change_item(target, options, change, lambda comp: apply_task_changes(comp, changed))


def complete_task(source_uid, uid, options):
    with write_session(options):
        target = task_target(source_uid, uid)
        change = Change("complete", {"done": True}, {"done": True})
        return change_item(target, options, change, lambda comp: set_task_done(comp, True))


def delete_task(source_uid, uid, options):
    with write_session(options):
        return delete_item(task_target(source_uid, uid), options)


# ============================
# Undo
# ============================
def target_for(kind, source_uid, uid):
    if kind == EVENT_KIND:
        return event_target(source_uid, uid)
    return task_target(source_uid, uid)


def check_revision(target, record):
    if item_revision(target.kind, target.comp, target.client) != record["revision"]:
        raise failure("Calendar: the item was changed after the AI did, so the undo was refused", "Change it back by hand in Google Calendar or Google Tasks")


def undo_add(record):
    target = target_for(record["kind"], record["source_uid"], record["uid"])
    check_revision(target, record)
    remove_from_calendar(target)
    verify_removed(target.client, target.uid)
    return confirmed(target.client, {"undone": "add", "uid": target.uid, "summary": record["summary"]})


def restore_properties(icomp, before):
    for kind in RESTORED_PROPERTIES:
        remove_property_kind(icomp, kind)
        prop = before.get_first_property(kind)
        if prop is not None:
            icomp.add_property(prop.clone())


def undo_modify(record):
    target = target_for(record["kind"], record["source_uid"], record["uid"])
    check_revision(target, record)
    before = component_from_text(record["before"])
    expected = item_fields(target.kind, wrap_component(before.clone()), target.client)
    restore_properties(target.comp.get_icalcomponent(), before)
    write_modify(target)
    verify_item(target.kind, target.client, target.uid, expected)
    return confirmed(target.client, {"undone": record["action"], "uid": target.uid, "summary": expected["summary"]})


def remove_evolution_properties(icomp):
    props = []
    prop = icomp.get_first_property(ICalGLib.PropertyKind.ANY_PROPERTY)
    while prop is not None:
        props.append(prop)
        prop = icomp.get_next_property(ICalGLib.PropertyKind.ANY_PROPERTY)
    for prop in props:
        if prop.get_property_name().startswith(X_EVOLUTION_PREFIX):
            icomp.remove_property(prop)


def copy_with_new_uid(icomp):
    remove_property_kind(icomp, ICalGLib.PropertyKind.UID_PROPERTY)
    icomp.set_uid(str(uuid.uuid4()))
    remove_evolution_properties(icomp)


def undo_delete(record):
    ext = CALENDAR_EXTENSION if record["kind"] == EVENT_KIND else TASK_EXTENSION
    client_type = ECal.ClientSourceType.EVENTS if record["kind"] == EVENT_KIND else ECal.ClientSourceType.TASKS
    _source, client = find_source_by_uid(ext, record["source_uid"], client_type)
    before = component_from_text(record["before"])
    expected = item_fields(record["kind"], wrap_component(before.clone()), client)
    copy_with_new_uid(before)
    uid = create_component(client, before)
    verify_item(record["kind"], client, uid, expected)
    return confirmed(client, {"undone": "delete", "uid": uid, "summary": expected["summary"]})


UNDO_ACTIONS = {
    "add": undo_add,
    "update": undo_modify,
    "complete": undo_modify,
    "delete": undo_delete,
}


def undo(journal, record_id):
    with journal_lock(journal):
        records = read_journal(journal)
        record = find_record(records, record_id)
        result = UNDO_ACTIONS[record["action"]](record)
        with after_write(journal):
            write_journal(journal, [item for item in records if item["id"] != record_id])
    return result


# ============================
# Entry point
# ============================
def parse_options(tokens, allowed, usage):
    values = {}
    while tokens:
        name = tokens.pop(0)
        if name not in allowed:
            fail(f"unknown option: {name}")
        if name == DRY_RUN_FLAG:
            values[name] = True
        elif tokens:
            values[name] = tokens.pop(0)
        else:
            fail(f"usage: {usage}")
    return values


# Positional arguments come first; an option is read only after them, so a title such as "--dry-run" stays a title.
def split_args(args, low, high, usage, allowed):
    if len(args) < low:
        fail(f"usage: {usage}")
    positional = list(args[:low])
    rest = list(args[low:])
    while rest and len(positional) < high and not rest[0].startswith("--"):
        positional.append(rest.pop(0))
    values = parse_options(rest, allowed, usage)
    options = Options(
        dry_run=values.get(DRY_RUN_FLAG, False),
        journal=values.get(JOURNAL_FLAG),
        expect=values.get(EXPECT_FLAG),
    )
    return positional, options


def expect_args(args, low, high, usage):
    if not low <= len(args) <= high:
        fail(f"usage: {usage}")


def run_read_command(command, args):
    if command == "events":
        expect_args(args, 2, 2, "events <YYYY-MM-DD> <YYYY-MM-DD>")
        return read_events(parse_day(args[0]), parse_day(args[1]))
    if command == "tasks":
        return read_tasks()
    if command == "sources":
        return source_rows()
    if command == "sync":
        expect_args(args, 0, 0, "sync")
        return sync_google_sources()
    if command == "get-event":
        expect_args(args, 2, 2, "get-event <source_uid> <uid>")
        return get_event(args[0], args[1])
    if command == "get-task":
        expect_args(args, 2, 2, "get-task <source_uid> <uid>")
        return get_task(args[0], args[1])
    return None


def run_write_command(command, args):
    if command == "add-event":
        positional, options = split_args(args, 4, 4, "add-event <source_name|default> <summary> <start ISO> <end ISO> [--journal <file>] [--dry-run]", WRITE_OPTIONS)
        return add_event(positional[0], positional[1], positional[2], positional[3], options)
    if command == "add-task":
        positional, options = split_args(args, 1, 2, "add-task <summary> [due YYYY-MM-DD] [--journal <file>] [--dry-run]", WRITE_OPTIONS)
        return add_task(positional[0], positional[1] if len(positional) == 2 else None, options)
    if command == "update-event":
        positional, options = split_args(args, 3, 3, "update-event <source_uid> <uid> <changes JSON: summary, start, end> [--expect <revision>] [--journal <file>] [--dry-run]", CHANGE_OPTIONS)
        return update_event(positional[0], positional[1], positional[2], options)
    if command == "update-task":
        positional, options = split_args(args, 3, 3, "update-task <source_uid> <uid> <changes JSON: summary, due, done> [--expect <revision>] [--journal <file>] [--dry-run]", CHANGE_OPTIONS)
        return update_task(positional[0], positional[1], positional[2], options)
    if command == "complete-task":
        positional, options = split_args(args, 2, 2, "complete-task <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]", CHANGE_OPTIONS)
        return complete_task(positional[0], positional[1], options)
    if command == "delete-event":
        positional, options = split_args(args, 2, 2, "delete-event <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]", CHANGE_OPTIONS)
        return delete_event(positional[0], positional[1], options)
    if command == "delete-task":
        positional, options = split_args(args, 2, 2, "delete-task <source_uid> <uid> [--expect <revision>] [--journal <file>] [--dry-run]", CHANGE_OPTIONS)
        return delete_task(positional[0], positional[1], options)
    return None


def run_undo_command(args):
    positional, _options = split_args(args, 2, 2, "undo <journal file> <record id>", set())
    return undo(positional[0], positional[1])


def run_command(argv):
    if not argv:
        fail("usage: eds_calendar.py events|tasks|sources|sync|get-event|get-task|add-event|add-task|update-event|update-task|complete-task|delete-event|delete-task|undo")
    command = argv[0]
    args = argv[1:]
    if command == "undo":
        return run_undo_command(args)
    for run in (run_read_command, run_write_command):
        result = run(command, args)
        if result is not None:
            return result
    fail(f"unknown command: {command}")


def main(argv):
    try:
        emit(run_command(argv))
        return 0
    except Exception as error:
        emit({"error": error_message(error), "kind": error_kind(error)})
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
