pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

/**
 * Calendar events and Google Tasks, read and written through
 * scripts/calendar/eds_calendar.py (Evolution Data Server).
 * `events` holds the range last given to loadRange(); `tasks` holds every task list.
 */
Singleton {
    id: root

    readonly property string scriptPath: Quickshell.shellPath("scripts/calendar/eds_calendar.py")
    readonly property int refreshIntervalMs: 300000

    property var events: []
    property var tasks: []
    property var sources: []
    property bool sourcesLoaded: false
    property string sourcesError: ""
    property string eventsError: ""
    property string tasksError: ""
    property string writeError: ""
    readonly property string error: root.writeError || root.sourcesError || root.tasksError || root.eventsError
    readonly property bool notConnected: root.sourcesError !== "" || (root.sourcesLoaded && root.sources.length === 0)
    readonly property bool loading: eventsProc.running || tasksProc.running || writeProc.running || sourcesProc.running
    property string rangeFrom: ""
    property string rangeTo: ""
    property var writeArgs: null
    property var failedWrite: null

    // ============================
    // Helpers
    // ============================
    function dayString(date) {
        const month = String(date.getMonth() + 1).padStart(2, "0")
        const day = String(date.getDate()).padStart(2, "0")
        return `${date.getFullYear()}-${month}-${day}`
    }

    function scriptCommand(args) {
        return ["python3", "-I", root.scriptPath, ...args]
    }

    function runScript(proc, args) {
        proc.start(root.scriptCommand(args))
    }

    // ============================
    // Main logic
    // ============================
    function refreshSources() {
        root.runScript(sourcesProc, ["sources"])
    }

    function refreshTasks() {
        root.runScript(tasksProc, ["tasks"])
    }

    function refreshEvents() {
        if (root.rangeFrom === "") return
        root.runScript(eventsProc, ["events", root.rangeFrom, root.rangeTo])
    }

    function refresh() {
        root.refreshSources()
        root.refreshTasks()
        root.refreshEvents()
    }

    function loadRange(from, to) {
        root.rangeFrom = root.dayString(from)
        root.rangeTo = root.dayString(to)
        root.refreshEvents()
    }

    function runWrite(args) {
        root.writeArgs = args
        root.runScript(writeProc, args)
    }

    // Re-runs the last failed write; otherwise re-reads sources, tasks and events.
    function retry() {
        if (root.failedWrite !== null) root.runWrite(root.failedWrite)
        else root.refresh()
    }

    function addEvent(source, summary, startIso, endIso) {
        root.runWrite(["add-event", source, summary, startIso, endIso])
    }

    function addTask(summary, due) {
        const args = ["add-task", summary]
        if (due) args.push(due)
        root.runWrite(args)
    }

    function completeTask(sourceUid, uid) {
        root.runWrite(["complete-task", sourceUid, uid])
    }

    Timer {
        interval: root.refreshIntervalMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    CalendarScriptProcess {
        id: sourcesProc
        onReplied: (data, errorText) => {
            root.sourcesError = errorText
            if (errorText !== "") return
            root.sources = data
            root.sourcesLoaded = true
        }
    }

    CalendarScriptProcess {
        id: eventsProc
        onReplied: (data, errorText) => {
            root.eventsError = errorText
            if (errorText === "") root.events = data
        }
    }

    CalendarScriptProcess {
        id: tasksProc
        onReplied: (data, errorText) => {
            root.tasksError = errorText
            if (errorText === "") root.tasks = data
        }
    }

    CalendarScriptProcess {
        id: writeProc
        onReplied: (data, errorText) => {
            root.writeError = errorText
            root.failedWrite = errorText === "" ? null : root.writeArgs
            root.refresh()
        }
    }
}
