pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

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
    property string readError: ""
    property string writeError: ""
    readonly property string error: root.writeError || root.readError || root.sourcesError
    readonly property bool notConnected: root.sourcesError !== "" || root.readError !== ""
        || (root.sourcesLoaded && root.sources.length === 0)
    property string rangeFrom: ""
    property string rangeTo: ""
    property var writeArgs: null
    property var failedWrite: null
    readonly property bool loading: eventsProc.running || tasksProc.running || writeProc.running || sourcesProc.running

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

    // Returns { data, error }; error is "" on success. Stderr is the error when stdout has no JSON.
    function parseReply(text, stderrText) {
        let data
        try {
            data = JSON.parse(text)
        } catch (e) {
            return { data: null, error: stderrText.trim() || "calendar script returned invalid JSON" }
        }
        if (data.error !== undefined) return { data: null, error: data.error }
        return { data: data, error: "" }
    }

    // ============================
    // Main logic
    // ============================
    function runScript(proc, args) {
        if (proc.running) proc.running = false
        proc.stdoutText = ""
        proc.stderrText = ""
        proc.exec(root.scriptCommand(args))
    }

    function refreshTasks() {
        root.runScript(tasksProc, ["tasks"])
    }

    function refreshEvents() {
        if (root.rangeFrom === "") return
        root.runScript(eventsProc, ["events", root.rangeFrom, root.rangeTo])
    }

    function refreshSources() {
        root.runScript(sourcesProc, ["sources"])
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

    // Re-runs the last failed write; otherwise re-reads tasks and events.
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

    Process {
        id: sourcesProc
        property string stdoutText: ""
        property string stderrText: ""
        stdout: StdioCollector { onStreamFinished: sourcesProc.stdoutText = text }
        stderr: StdioCollector { onStreamFinished: sourcesProc.stderrText = text }
        onExited: {
            const reply = root.parseReply(sourcesProc.stdoutText, sourcesProc.stderrText)
            root.sourcesError = reply.error
            if (reply.error !== "") return
            root.sources = reply.data
            root.sourcesLoaded = true
        }
    }

    Process {
        id: eventsProc
        property string stdoutText: ""
        property string stderrText: ""
        stdout: StdioCollector { onStreamFinished: eventsProc.stdoutText = text }
        stderr: StdioCollector { onStreamFinished: eventsProc.stderrText = text }
        onExited: {
            const reply = root.parseReply(eventsProc.stdoutText, eventsProc.stderrText)
            root.readError = reply.error
            if (reply.error === "") root.events = reply.data
        }
    }

    Process {
        id: tasksProc
        property string stdoutText: ""
        property string stderrText: ""
        stdout: StdioCollector { onStreamFinished: tasksProc.stdoutText = text }
        stderr: StdioCollector { onStreamFinished: tasksProc.stderrText = text }
        onExited: {
            const reply = root.parseReply(tasksProc.stdoutText, tasksProc.stderrText)
            root.readError = reply.error
            if (reply.error === "") root.tasks = reply.data
        }
    }

    Process {
        id: writeProc
        property string stdoutText: ""
        property string stderrText: ""
        stdout: StdioCollector { onStreamFinished: writeProc.stdoutText = text }
        stderr: StdioCollector { onStreamFinished: writeProc.stderrText = text }
        onExited: {
            const reply = root.parseReply(writeProc.stdoutText, writeProc.stderrText)
            root.writeError = reply.error
            root.failedWrite = reply.error === "" ? null : root.writeArgs
            root.refresh()
        }
    }
}
