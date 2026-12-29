pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Calendar events and Google Tasks, read and written through
 * scripts/calendar/eds_calendar.py (Evolution Data Server).
 * `events` holds the range last given to loadRange(); `tasks` holds every task list.
 * `sync()` asks Google for fresh data first, then re-reads; `syncError` holds its last failure.
 */
Singleton {
    id: root

    readonly property string scriptPath: Quickshell.shellPath("scripts/calendar/eds_calendar.py")
    readonly property int refreshIntervalMs: 300000
    readonly property int sourcesRetryIntervalMs: 10000
    readonly property string goaAccountsPath: FileUtils.trimFileProtocol(`${Directories.config}/goa-1.0/accounts.conf`)
    readonly property var googleProviderPattern: /^Provider=google\s*$/m
    readonly property string registryService: "evolution-source-registry"

    property var events: []
    property var tasks: []
    property var sources: []
    property bool sourcesLoaded: false
    property string sourcesError: ""
    property string sourcesErrorKind: ""
    property string sourcesWarning: ""
    property string eventsError: ""
    property string eventsErrorKind: ""
    property string eventsWarning: ""
    property string tasksError: ""
    property string tasksErrorKind: ""
    property string tasksWarning: ""
    property string writeError: ""
    property string writeErrorKind: ""
    property string writeWarning: ""
    property string syncError: ""
    property string syncErrorKind: ""
    property string syncWarning: ""
    readonly property var failures: [
        { text: root.writeError, kind: root.writeErrorKind },
        { text: root.sourcesError, kind: root.sourcesErrorKind },
        { text: root.tasksError, kind: root.tasksErrorKind },
        { text: root.eventsError, kind: root.eventsErrorKind },
        { text: root.syncError, kind: root.syncErrorKind }
    ]
    readonly property var failure: root.firstFailure()
    readonly property string error: root.failure.text
    readonly property string errorKind: root.failure.kind
    readonly property string warning: root.sourcesWarning || root.eventsWarning || root.tasksWarning || root.writeWarning || root.syncWarning
    readonly property string problem: root.error || root.warning
    readonly property bool notConnected: root.sourcesError !== "" || (root.sourcesLoaded && root.sources.length === 0)
    readonly property bool loading: eventsProc.running || tasksProc.running || writeProc.running || sourcesProc.running
    readonly property bool syncing: syncProc.running
    readonly property bool noGoogleSource: root.sources.length === 0 && (root.sourcesLoaded || root.errorKind === "no_account")
    readonly property bool sourcesRetryNeeded: root.errorKind === "missing_package" || root.noGoogleSource
    property string handledAccountsText: ""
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

    function firstFailure() {
        return root.failures.find(item => item.text !== "") || { text: "", kind: "" }
    }

    function syncFailureText(data) {
        if (data.failed.length === 0) return ""
        const names = data.failed.map(item => item.name).join(", ")
        return Translation.tr("Could not sync: %1. Press Reload to try again.").arg(names)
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

    // Asks Google for fresh data, then re-reads everything.
    function sync() {
        if (root.syncing) return
        root.runScript(syncProc, ["sync"])
    }

    function onSourcesReplied(data, errorText, errorKind, warningText) {
        const hadNoSources = root.sources.length === 0 || root.sourcesError !== ""
        root.sourcesError = errorText
        root.sourcesErrorKind = errorKind
        root.sourcesWarning = warningText
        if (errorText !== "") return
        root.sources = data
        root.sourcesLoaded = true
        if (hadNoSources && data.length > 0) {
            root.refreshTasks()
            root.refreshEvents()
        }
    }

    // Restarts the registry once per change of accounts.conf that adds a Google account while no source exists.
    function onAccountsLoaded(text) {
        const changed = text !== root.handledAccountsText
        root.handledAccountsText = text
        if (!changed || !root.noGoogleSource) return
        if (root.googleProviderPattern.test(text)) registryRestartProc.running = true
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
        onReplied: (data, errorText, errorKind, warningText) => root.onSourcesReplied(data, errorText, errorKind, warningText)
    }

    CalendarScriptProcess {
        id: eventsProc
        onReplied: (data, errorText, errorKind, warningText) => {
            root.eventsError = errorText
            root.eventsErrorKind = errorKind
            root.eventsWarning = warningText
            if (errorText === "") root.events = data
        }
    }

    CalendarScriptProcess {
        id: tasksProc
        onReplied: (data, errorText, errorKind, warningText) => {
            root.tasksError = errorText
            root.tasksErrorKind = errorKind
            root.tasksWarning = warningText
            if (errorText === "") root.tasks = data
        }
    }

    CalendarScriptProcess {
        id: writeProc
        onReplied: (data, errorText, errorKind, warningText) => {
            root.writeError = errorText
            root.writeErrorKind = errorKind
            root.writeWarning = warningText
            root.failedWrite = errorText === "" ? null : root.writeArgs
            root.refresh()
        }
    }

    CalendarScriptProcess {
        id: syncProc
        onReplied: (data, errorText, errorKind, warningText) => {
            root.syncWarning = warningText
            if (errorText !== "") {
                root.syncError = errorText
                root.syncErrorKind = errorKind
            } else {
                root.syncError = root.syncFailureText(data)
                root.syncErrorKind = "other"
            }
            root.refresh()
        }
    }

    Process {
        id: registryRestartProc
        command: ["systemctl", "--user", "restart", root.registryService]
        stderr: StdioCollector { id: registryRestartError }
        onExited: exitCode => {
            if (exitCode !== 0) console.warn("[Calendar] restart of", root.registryService, "failed:", registryRestartError.text.trim())
            root.refresh()
        }
    }

    FileView {
        id: accountsFile
        path: root.goaAccountsPath
        watchChanges: root.noGoogleSource
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.onAccountsLoaded(text())
    }

    Timer {
        id: sourcesRetryTimer
        interval: root.sourcesRetryIntervalMs
        running: root.sourcesRetryNeeded
        repeat: true
        onTriggered: {
            root.refreshSources()
            accountsFile.reload()
        }
    }
}
