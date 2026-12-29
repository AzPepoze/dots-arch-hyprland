import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

/**
 * One run of scripts/calendar/eds_calendar.py. `replied(data, errorText, errorKind, warningText)` fires when the
 * process exits: errorText is "" on success, else the script's message; errorKind is "missing_package", "no_account" or "other";
 * warningText is the stderr of a successful run (skipped calendars). A run replaced by start() reports nothing.
 */
Scope {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int timeLimitMs: 60000

    // ============================
    // State
    // ============================
    readonly property bool running: runner.running
    property string stdoutText: ""
    property string stderrText: ""
    property bool timedOut: false
    property bool ignoreExit: false

    signal replied(var data, string errorText, string errorKind, string warningText)

    // ============================
    // Helpers
    // ============================
    function failure(errorText, errorKind) {
        return { data: null, errorText: errorText, errorKind: errorKind, warningText: "" }
    }

    function parseStdout() {
        try {
            return JSON.parse(root.stdoutText)
        } catch (e) {
            return null
        }
    }

    function timeoutFailure() {
        const seconds = root.timeLimitMs / 1000
        return root.failure(Translation.tr("Calendar script did not answer in %1 s. Try again; if it repeats, check that evolution-data-server runs.").arg(seconds), "other")
    }

    function crashFailure(exitCode) {
        const detail = root.stderrText.trim() || Translation.tr("no error output")
        return root.failure(Translation.tr("Calendar script crashed with exit code %1. Try again; if it repeats, run scripts/calendar/eds_calendar.py by hand to see the error. (detail: %2)").arg(exitCode).arg(detail), "other")
    }

    function scriptFailure(reply) {
        return root.failure(reply.error, reply.kind || "other")
    }

    function parseReply(exitCode) {
        if (root.timedOut) return root.timeoutFailure()
        const reply = root.parseStdout()
        if (!reply) return root.crashFailure(exitCode)
        if (reply.error !== undefined) return root.scriptFailure(reply)
        return { data: reply, errorText: "", errorKind: "", warningText: root.stderrText.trim() }
    }

    // ============================
    // Main logic
    // ============================
    function stopRunning() {
        if (!root.running) return
        root.ignoreExit = true
        runner.running = false
    }

    function start(command) {
        root.stopRunning()
        root.stdoutText = ""
        root.stderrText = ""
        root.timedOut = false
        runner.exec(command)
        timeLimit.restart()
    }

    function timeOut() {
        root.timedOut = true
        runner.running = false
    }

    Process {
        id: runner
        stdout: StdioCollector { onStreamFinished: root.stdoutText = text }
        stderr: StdioCollector { onStreamFinished: root.stderrText = text }
        onExited: exitCode => {
            timeLimit.stop()
            if (root.ignoreExit) {
                root.ignoreExit = false
                return
            }
            const reply = root.parseReply(exitCode)
            root.replied(reply.data, reply.errorText, reply.errorKind, reply.warningText)
        }
    }

    Timer {
        id: timeLimit
        interval: root.timeLimitMs
        onTriggered: root.timeOut()
    }
}
