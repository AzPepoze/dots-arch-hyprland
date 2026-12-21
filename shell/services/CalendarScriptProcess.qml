import QtQuick
import Quickshell.Io

/**
 * One run of scripts/calendar/eds_calendar.py. `replied(data, errorText)` fires when the
 * process exits: errorText is "" on success, else the script's error, or its stderr when stdout has no JSON.
 */
Process {
    id: root

    property string stdoutText: ""
    property string stderrText: ""

    signal replied(var data, string errorText)

    // ============================
    // Helpers
    // ============================
    function parseReply() {
        let data
        try {
            data = JSON.parse(root.stdoutText)
        } catch (e) {
            return { data: null, errorText: root.stderrText.trim() || "calendar script returned invalid JSON" }
        }
        if (data.error !== undefined) return { data: null, errorText: data.error }
        return { data: data, errorText: "" }
    }

    // ============================
    // Main logic
    // ============================
    function start(command) {
        if (root.running) root.running = false
        root.stdoutText = ""
        root.stderrText = ""
        root.exec(command)
    }

    stdout: StdioCollector { onStreamFinished: root.stdoutText = text }
    stderr: StdioCollector { onStreamFinished: root.stderrText = text }
    onExited: {
        const reply = root.parseReply()
        root.replied(reply.data, reply.errorText)
    }
}
