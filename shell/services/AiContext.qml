pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.common
import qs.services

/**
 * Desktop context for the shell's AI: the time, open windows, today's day and
 * the media, weather and system state the shell already holds.
 * `text` is rebuilt by snapshot() and when a source changes (at most once per sourceRefreshMs).
 */
Singleton {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int maxTextLength: 2000
    readonly property int maxTitleLength: 80
    readonly property int maxWindows: 20
    readonly property int maxTasks: 15
    readonly property int sourceRefreshMs: 2000

    // ============================
    // State
    // ============================
    readonly property string text: root._text
    property string _text: ""
    property bool _refreshQueued: false

    // ============================
    // Helpers
    // ============================
    function oneLine(value) {
        return String(value ?? "").replace(/[\r\n]+/g, " ").trim()
    }

    function cutTitle(value) {
        return root.oneLine(value).slice(0, root.maxTitleLength)
    }

    function fitToLimit(lines) {
        let kept = []
        for (const line of lines) {
            const candidate = [...kept, line].join("\n")
            if (candidate.length > root.maxTextLength) break
            kept = [...kept, line]
        }
        return kept.join("\n")
    }

    // ============================
    // Parts
    // ============================
    function nowLine() {
        const now = new Date()
        now.setSeconds(0, 0)
        return `Now: ${Qt.formatDateTime(now, "dddd, d MMMM yyyy, HH:mm, t")}`
    }

    function activeWindowLines() {
        const toplevel = ToplevelManager.activeToplevel
        if (!toplevel || (!toplevel.appId && !toplevel.title)) return []
        return [`Active window: ${root.oneLine(toplevel.appId)} - ${root.cutTitle(toplevel.title)}`]
    }

    function windowRow(win) {
        return `- workspace ${win.workspace.id}: ${root.oneLine(win.class)} - ${root.cutTitle(win.title)}`
    }

    function openWindowLines() {
        const rows = HyprlandData.windowList.slice(0, root.maxWindows).map(root.windowRow)
        if (rows.length === 0) return []
        return ["Open windows:", ...rows]
    }

    function eventSpan(event) {
        if (event.allDay) return "all day"
        return `${event.start.slice(11, 16)}-${event.end.slice(11, 16)}`
    }

    function eventRow(event) {
        return `- ${root.eventSpan(event)}, ${root.oneLine(event.summary)}`
    }

    // An all-day event ends on the day after its last day.
    function isOnDay(event, day) {
        const startDay = event.start.slice(0, 10)
        const endDay = event.end.slice(0, 10)
        if (startDay === day) return true
        return startDay < day && (event.allDay ? endDay > day : endDay >= day)
    }

    function todayEventLines() {
        if (CalendarSync.eventsError !== "") return [`Calendar events could not be read: ${root.oneLine(CalendarSync.eventsError)}`]
        const today = Qt.formatDate(new Date(), "yyyy-MM-dd")
        const rows = CalendarSync.events
            .filter(event => root.isOnDay(event, today))
            .map(root.eventRow)
        if (rows.length === 0) return []
        return ["Today's events:", ...rows]
    }

    function taskRow(task) {
        if (!task.due) return `- ${root.oneLine(task.summary)}`
        return `- ${root.oneLine(task.summary)}, due ${task.due}`
    }

    function openTaskLines() {
        if (CalendarSync.tasksError !== "") return [`Google Tasks could not be read: ${root.oneLine(CalendarSync.tasksError)}`]
        const rows = CalendarSync.tasks
            .filter(task => !task.done)
            .slice(0, root.maxTasks)
            .map(root.taskRow)
        if (rows.length === 0) return []
        return ["Open tasks:", ...rows]
    }

    function playingLines() {
        const player = MprisController.activePlayer
        if (!player) return []
        const title = [root.oneLine(player.trackTitle), root.oneLine(player.trackArtist)].filter(Boolean).join(" - ")
        if (title === "") return []
        return [`Playing: ${title}`]
    }

    function weatherLines() {
        const data = Weather.data
        if (!data.temp) return []
        const fields = [data.city, data.temp, data.description].map(value => root.oneLine(value)).filter(Boolean)
        return [`Weather: ${fields.join(", ")}`]
    }

    function batteryText() {
        const percent = Math.round(Battery.percentage * 100)
        const charging = Battery.isCharging ? " (charging)" : ""
        return `battery ${percent}%${charging}`
    }

    function systemLines() {
        const fields = [root.oneLine(SystemInfo.distroName)]
        if (Battery.available) fields.push(root.batteryText())
        return [`System: ${fields.join(", ")}`]
    }

    // ============================
    // Main logic
    // ============================
    // Open windows go last: the longest part is the one cut at the limit.
    function collectLines() {
        const context = Config.options.sidebar.ai.context
        const parts = [[root.nowLine()]]
        if (context.windows) parts.push(root.activeWindowLines())
        if (context.calendar) parts.push(root.todayEventLines(), root.openTaskLines())
        if (context.media) parts.push(root.playingLines())
        if (context.weather) parts.push(root.weatherLines())
        if (context.system) parts.push(root.systemLines())
        if (context.windows) parts.push(root.openWindowLines())
        return [].concat(...parts)
    }

    function rebuild() {
        root._text = root.fitToLimit(root.collectLines())
    }

    function snapshot() {
        root.rebuild()
        return root.text
    }

    function scheduleRefresh() {
        if (root._refreshQueued) return
        root._refreshQueued = true
        refreshTimer.restart()
    }

    Component.onCompleted: root.rebuild()

    Timer {
        id: refreshTimer
        interval: root.sourceRefreshMs
        repeat: false
        onTriggered: {
            root._refreshQueued = false
            root.rebuild()
        }
    }

    Connections {
        target: HyprlandData
        function onWindowListChanged() { root.scheduleRefresh() }
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() { root.scheduleRefresh() }
    }

    Connections {
        target: CalendarSync
        function onEventsChanged() { root.scheduleRefresh() }
        function onTasksChanged() { root.scheduleRefresh() }
    }

    Connections {
        target: MprisController
        function onActiveTrackChanged() { root.scheduleRefresh() }
    }

    Connections {
        target: Weather
        function onDataChanged() { root.scheduleRefresh() }
    }

    Connections {
        target: Battery
        function onAvailableChanged() { root.scheduleRefresh() }
        function onPercentageChanged() { root.scheduleRefresh() }
        function onIsChargingChanged() { root.scheduleRefresh() }
    }
}
