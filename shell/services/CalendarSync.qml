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
    property string error: ""
    property string rangeFrom: ""
    property string rangeTo: ""
    readonly property bool loading: eventsProc.running || tasksProc.running || writeProc.running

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

    function replyData(text) {
        let data
        try {
            data = JSON.parse(text)
        } catch (e) {
            root.error = "calendar script returned invalid JSON"
            return null
        }
        if (data.error !== undefined) {
            root.error = data.error
            return null
        }
        root.error = ""
        return data
    }

    // ============================
    // Main logic
    // ============================
    function runScript(proc, args) {
        if (proc.running) proc.running = false
        proc.exec(root.scriptCommand(args))
    }

    function refreshTasks() {
        root.runScript(tasksProc, ["tasks"])
    }

    function refreshEvents() {
        if (root.rangeFrom === "") return
        root.runScript(eventsProc, ["events", root.rangeFrom, root.rangeTo])
    }

    function refresh() {
        root.refreshTasks()
        root.refreshEvents()
    }

    function loadRange(from, to) {
        root.rangeFrom = root.dayString(from)
        root.rangeTo = root.dayString(to)
        root.refreshEvents()
    }

    function runWrite(args) {
        root.runScript(writeProc, args)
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
        id: eventsProc
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.replyData(text)
                if (data !== null) root.events = data
            }
        }
    }

    Process {
        id: tasksProc
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.replyData(text)
                if (data !== null) root.tasks = data
            }
        }
    }

    Process {
        id: writeProc
        stdout: StdioCollector {
            onStreamFinished: root.replyData(text)
        }
        onExited: root.refresh()
    }
}
