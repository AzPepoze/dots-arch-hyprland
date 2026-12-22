#!/usr/bin/env python3
"""Google calendar events and tasks through Evolution Data Server, printed as JSON."""
import datetime
import json
import sys
import uuid
from concurrent.futures import ThreadPoolExecutor

import gi

gi.require_version("ECal", "2.0")
gi.require_version("EDataServer", "1.2")
gi.require_version("ICalGLib", "4.0")
from gi.repository import ECal, EDataServer, ICalGLib  # noqa: E402

# ============================
# Config
# ============================
CONNECT_TIMEOUT_SECONDS = 5
# guint32 -1: read the local copy at once, without waiting for a connection
NO_CONNECT_WAIT = 0xFFFFFFFF
PRODID = "-//dots-arch-hyprland//eds_calendar//EN"
DRY_RUN_FLAG = "--dry-run"
CALENDAR_EXTENSION = EDataServer.SOURCE_EXTENSION_CALENDAR
TASK_EXTENSION = EDataServer.SOURCE_EXTENSION_TASK_LIST
GOOGLE_BACKENDS = {CALENDAR_EXTENSION: "caldav", TASK_EXTENSION: "gtasks"}

# ============================
# Helpers
# ============================
class UsageError(Exception):
    pass


def emit(payload):
    print(json.dumps(payload, ensure_ascii=False))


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


def open_client(source, client_type):
    client = ECal.Client.connect_sync(source, client_type, CONNECT_TIMEOUT_SECONDS, None)
    if client is None:
        raise RuntimeError(f"cannot connect to source {source.get_display_name()}")
    return client


def open_readable_client(source, client_type):
    client = ECal.Client.connect_sync(source, client_type, NO_CONNECT_WAIT, None)
    if client is None:
        print(f"skipped source {source.get_display_name()}: connect failed", file=sys.stderr)
    return client


def find_source_by_name(extension, name, client_type):
    for source in google_sources(extension):
        if source.get_display_name() == name:
            return source, open_client(source, client_type)
    raise RuntimeError(f"no source named {name}")


def find_source_by_uid(extension, uid, client_type):
    google_uids = {source.get_uid() for source in google_sources(extension)}
    if uid not in google_uids:
        raise RuntimeError(f"no Google source with uid {uid}")
    source = registry().ref_source(uid)
    return source, open_client(source, client_type)


def pick_writable_source(extension, client_type):
    for source in google_sources(extension):
        client = open_client(source, client_type)
        if source.get_writable() and not client.is_readonly():
            return source, client
    raise RuntimeError(f"no writable {GOOGLE_BACKENDS[extension]} source")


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
# Events
# ============================
def read_components(client, sexp):
    ok, comps = client.get_object_list_as_comps_sync(sexp, None)
    if not ok:
        raise RuntimeError("cannot list objects")
    return comps


# Each source takes over a second to open, so all are read at the same time.
def read_all_sources(extension, read_source):
    sources = google_sources(extension)
    with ThreadPoolExecutor(max_workers=max(1, len(sources))) as pool:
        rows_by_source = list(pool.map(read_source, sources))
    return [row for rows in rows_by_source for row in rows]


def read_event_instances(client, source_name, start_day, end_day):
    start_text = f"{start_day:%Y%m%d}T000000Z"
    end_text = f"{end_day:%Y%m%d}T235959Z"
    sexp = f'(occur-in-time-range? (make-time "{start_text}") (make-time "{end_text}"))'
    comps_by_uid = {comp.get_uid(): comp for comp in read_components(client, sexp)}
    instances = []

    def keep_instance(comp, start, end, *_extra):
        uid = comp.get_uid()
        if uid in comps_by_uid:
            instances.append(event_instance(source_name, comps_by_uid[uid], start, end))
        return True

    client.generate_instances_sync(day_epoch(start_day, False), day_epoch(end_day, True), None, keep_instance, None)
    return instances


def event_instance(source_name, comp, start, end):
    all_day = start.is_date()
    row = {
        "uid": comp.get_uid(),
        "source": source_name,
        "summary": summary_text(comp),
        "start": epoch_to_iso(start.as_timet(), all_day),
        "end": epoch_to_iso(end.as_timet(), all_day),
        "allDay": all_day,
    }
    return (start.as_timet(), row)


def read_source_events(source, start_day, end_day):
    client = open_readable_client(source, ECal.ClientSourceType.EVENTS)
    if client is None:
        return []
    return read_event_instances(client, source.get_display_name(), start_day, end_day)


def read_events(start_day, end_day):
    instances = read_all_sources(CALENDAR_EXTENSION, lambda source: read_source_events(source, start_day, end_day))
    instances.sort(key=lambda instance: instance[0])
    return [row for _start, row in instances]


# ============================
# Tasks
# ============================
def due_iso(client, comp):
    due = comp.get_due()
    if due is None or due.get_value() is None:
        return None
    value = due.get_value()
    if value.is_date():
        return f"{value.get_year():04d}-{value.get_month():02d}-{value.get_day():02d}"
    zone = None
    tzid = due.get_tzid()
    if tzid:
        ok, zone = client.get_timezone_sync(tzid, None)
        if not ok:
            raise RuntimeError("cannot read task due time zone")
    return epoch_to_iso(value.as_timet_with_zone(zone), False)


def task_row(source, client, comp):
    return {
        "uid": comp.get_uid(),
        "source_uid": source.get_uid(),
        "list": source.get_display_name(),
        "summary": summary_text(comp),
        "done": comp.get_status() == ICalGLib.PropertyStatus.COMPLETED,
        "due": due_iso(client, comp),
    }


def read_source_tasks(source):
    client = open_readable_client(source, ECal.ClientSourceType.TASKS)
    if client is None:
        return []
    return [task_row(source, client, comp) for comp in read_components(client, "#t")]


def read_tasks():
    return read_all_sources(TASK_EXTENSION, read_source_tasks)


# ============================
# Writes
# ============================
def create_object(client, ical_text, dry_run):
    if dry_run:
        return {"dry_run": ical_text}
    calendar = ICalGLib.Component.new_from_string(ical_text)
    component = calendar.get_first_component(ICalGLib.ComponentKind.ANY_COMPONENT)
    ok, uid = client.create_object_sync(component, ECal.OperationFlags.NONE, None)
    if not ok:
        raise RuntimeError("cannot create object")
    return {"uid": uid}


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


def add_event(source_name, summary, start_text, end_text, dry_run):
    start = parse_moment(start_text)
    end = parse_moment(end_text)
    if end <= start:
        fail("end must be after start")
    if source_name == "default":
        source, client = pick_writable_source(CALENDAR_EXTENSION, ECal.ClientSourceType.EVENTS)
    else:
        source, client = find_source_by_name(CALENDAR_EXTENSION, source_name, ECal.ClientSourceType.EVENTS)
    return create_object(client, event_ics(str(uuid.uuid4()), summary, start, end), dry_run)


def add_task(summary, due_text, dry_run):
    due = parse_day(due_text) if due_text else None
    source, client = pick_writable_source(TASK_EXTENSION, ECal.ClientSourceType.TASKS)
    return create_object(client, task_ics(str(uuid.uuid4()), summary, due), dry_run)


def complete_task(source_uid, uid, dry_run):
    source, client = find_source_by_uid(TASK_EXTENSION, source_uid, ECal.ClientSourceType.TASKS)
    if dry_run:
        return {"dry_run": "complete", "uid": uid}
    ok, icomp = client.get_object_sync(uid, None, None)
    if not ok:
        raise RuntimeError("cannot read task")
    comp = ECal.Component.new()
    comp.set_icalcomponent(icomp)
    comp.set_status(ICalGLib.PropertyStatus.COMPLETED)
    comp.set_completed(ICalGLib.Time.new_current_with_zone(ICalGLib.Timezone.get_utc_timezone()))
    client.modify_object_sync(comp.get_icalcomponent(), ECal.ObjModType.THIS, ECal.OperationFlags.NONE, None)
    return {"uid": uid, "done": True}


def delete_object(extension, client_type, source_uid, uid, dry_run):
    source, client = find_source_by_uid(extension, source_uid, client_type)
    if dry_run:
        return {"dry_run": "delete", "uid": uid}
    client.remove_object_sync(uid, None, ECal.ObjModType.THIS, ECal.OperationFlags.NONE, None)
    return {"deleted": uid}


# ============================
# Entry point
# ============================
def take_flag(args, flag):
    if flag in args:
        return True, [arg for arg in args if arg != flag]
    return False, args


def expect_args(args, low, high, usage):
    if not low <= len(args) <= high:
        fail(f"usage: {usage}")


def run_command(argv):
    if not argv:
        fail("usage: eds_calendar.py events|tasks|sources|add-event|add-task|complete-task|delete-event|delete-task")
    command = argv[0]
    dry_run, args = take_flag(argv[1:], DRY_RUN_FLAG)
    if command == "events":
        expect_args(args, 2, 2, "events <YYYY-MM-DD> <YYYY-MM-DD>")
        return read_events(parse_day(args[0]), parse_day(args[1]))
    if command == "tasks":
        return read_tasks()
    if command == "sources":
        return source_rows()
    if command == "add-event":
        expect_args(args, 4, 4, "add-event <source_name|default> <summary> <start ISO> <end ISO>")
        return add_event(args[0], args[1], args[2], args[3], dry_run)
    if command == "add-task":
        expect_args(args, 1, 2, "add-task <summary> [due YYYY-MM-DD]")
        return add_task(args[0], args[1] if len(args) == 2 else None, dry_run)
    if command == "complete-task":
        expect_args(args, 2, 2, "complete-task <source_uid> <uid>")
        return complete_task(args[0], args[1], dry_run)
    if command == "delete-event":
        expect_args(args, 2, 2, "delete-event <source_uid> <uid>")
        return delete_object(CALENDAR_EXTENSION, ECal.ClientSourceType.EVENTS, args[0], args[1], dry_run)
    if command == "delete-task":
        expect_args(args, 2, 2, "delete-task <source_uid> <uid>")
        return delete_object(TASK_EXTENSION, ECal.ClientSourceType.TASKS, args[0], args[1], dry_run)
    fail(f"unknown command: {command}")


def main(argv):
    try:
        emit(run_command(argv))
        return 0
    except Exception as error:
        emit({"error": str(error)})
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
