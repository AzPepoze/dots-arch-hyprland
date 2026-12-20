pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Minutes the PC was on, per day, stored as {"YYYY-MM-DD": minutes}.
 * Adds one minute per minute while the shell runs. On first run the history
 * is rebuilt from `last -x -F` (reboot to shutdown sessions).
 */
Singleton {
    id: root

    readonly property string filePath: FileUtils.trimFileProtocol(`${Directories.state}/user/pc_usage.json`)
    readonly property int minuteMs: 60000
    readonly property string backfillPattern: "^reboot\\s+system boot"
    readonly property string dateRegex: "(\\w{3} \\w{3} +\\d+ \\d+:\\d+:\\d+ \\d{4})"

    property var days: ({})
    property real totalThisYear: 0
    property bool ready: false

    // ============================
    // Helpers
    // ============================
    function dayKey(date) {
        const month = String(date.getMonth() + 1).padStart(2, "0")
        const day = String(date.getDate()).padStart(2, "0")
        return `${date.getFullYear()}-${month}-${day}`
    }

    function dayHours(date) {
        return (root.days[root.dayKey(date)] ?? 0) / 60
    }

    function parseLastDate(text) {
        const parts = /(\w{3}) (\w{3}) +(\d+) (\d+:\d+:\d+) (\d{4})/.exec(text)
        if (!parts) return null
        return new Date(`${parts[2]} ${parts[3]} ${parts[5]} ${parts[4]}`)
    }

    function parseSession(line) {
        const match = new RegExp(`${root.dateRegex} - (${root.dateRegex}|still running)`).exec(line)
        if (!match) return null
        const start = root.parseLastDate(match[1])
        const end = match[2] === "still running" ? new Date() : root.parseLastDate(match[2])
        if (!start || !end) return null
        return { start: start, end: end }
    }

    function addMinutesBetween(start, end) {
        let cursor = new Date(start)
        while (cursor < end) {
            const nextDay = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() + 1)
            const stop = nextDay < end ? nextDay : end
            const minutes = Math.round((stop - cursor) / root.minuteMs)
            root.addDayMinutes(root.dayKey(cursor), minutes)
            cursor = stop
        }
    }

    function addDayMinutes(key, minutes) {
        const next = Object.assign({}, root.days)
        next[key] = (next[key] ?? 0) + minutes
        root.days = next
    }

    function refreshTotal() {
        const year = String(new Date().getFullYear())
        const minutes = Object.keys(root.days)
            .filter(key => key.startsWith(year))
            .reduce((sum, key) => sum + root.days[key], 0)
        root.totalThisYear = minutes / 60
    }

    // ============================
    // Main logic
    // ============================
    function backfillFromLast(text) {
        const lines = text.split("\n").filter(line => new RegExp(root.backfillPattern).test(line))
        for (const line of lines) {
            const session = root.parseSession(line)
            if (session) root.addMinutesBetween(session.start, session.end)
        }
        root.saveAndRefresh()
    }

    function recordMinute() {
        root.addDayMinutes(root.dayKey(new Date()), 1)
        root.saveAndRefresh()
    }

    function saveAndRefresh() {
        usageFile.setText(JSON.stringify(root.days))
        root.refreshTotal()
    }

    Process {
        id: lastProc
        command: ["last", "-x", "-F"]
        stdout: StdioCollector {
            onStreamFinished: root.backfillFromLast(this.text)
        }
    }

    FileView {
        id: usageFile
        path: Qt.resolvedUrl(root.filePath)
        printErrors: false
        onLoaded: {
            root.days = JSON.parse(usageFile.text())
            root.refreshTotal()
            root.ready = true
        }
        onLoadFailed: (error) => {
            if (error == FileViewError.FileNotFound) {
                root.days = {}
                root.ready = true
                lastProc.running = true
            } else {
                console.log("[PcUsage] Error loading file: " + error)
            }
        }
    }

    Timer {
        interval: root.minuteMs
        running: root.ready
        repeat: true
        onTriggered: root.recordMinute()
    }
}
