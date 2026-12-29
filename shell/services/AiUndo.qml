pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Undo for the calendar changes the AI made. Reads the journal that
 * scripts/calendar/eds_calendar.py writes. `latest` is the newest record that is
 * under an hour old and newer than the last dismissal, else null.
 */
Singleton {
    id: root

    readonly property string journalPath: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/quickshell/ai-undo.json`
    readonly property int maxAgeMs: 60 * 60 * 1000
    readonly property int clockIntervalMs: 60000
    readonly property bool running: undoProc.running
    property var records: []
    property real now: Date.now()
    property real dismissedTime: 0
    property string lastRecordId: ""
    property string errorText: ""
    property string journalError: ""
    readonly property var latest: root.newestOf(root.records.filter(record => root.isShown(record)))

    // ============================
    // Helpers
    // ============================
    function parseRecords(text) {
        root.journalError = "";
        if (text.trim().length === 0) return [];
        try {
            const parsed = JSON.parse(text);
            if (Array.isArray(parsed)) return parsed;
            root.journalError = Translation.tr("The undo journal is not a list, so undo is unavailable. Delete %1 to reset it.").arg(root.journalPath);
            return [];
        } catch (error) {
            const detail = error.message ?? String(error);
            root.journalError = Translation.tr("The undo journal could not be read, so undo is unavailable. Delete %1 to reset it. Detail: %2").arg(root.journalPath).arg(detail);
            return [];
        }
    }

    function newestOf(list) {
        if (list.length === 0) return null;
        return list.reduce((newest, record) => record.time > newest.time ? record : newest);
    }

    function isShown(record) {
        return record.time > root.now - root.maxAgeMs && record.time > root.dismissedTime;
    }

    function undoCommand(recordId) {
        return CalendarSync.scriptCommand(["undo", root.journalPath, recordId]);
    }

    // ============================
    // Main logic
    // ============================
    function acceptRecords(list) {
        const newest = root.newestOf(list);
        const newestId = newest === null ? "" : newest.id;
        if (newestId !== root.lastRecordId) root.errorText = "";
        root.lastRecordId = newestId;
        root.records = list;
    }

    function undo() {
        if (root.running || root.latest === null) return;
        root.errorText = "";
        undoProc.start(root.undoCommand(root.latest.id));
    }

    function dismiss() {
        if (root.latest !== null) root.dismissedTime = root.latest.time;
    }

    Timer {
        interval: root.clockIntervalMs
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    // A missing journal means no records; it is not an error.
    FileView {
        id: journalView
        path: root.journalPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.acceptRecords(root.parseRecords(text()))
        onLoadFailed: error => root.acceptRecords([])
    }

    CalendarScriptProcess {
        id: undoProc
        onReplied: (data, errorText) => {
            root.errorText = errorText;
            if (errorText === "") CalendarSync.refresh();
        }
    }
}
