import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import qs.modules.ii.sidebarRight.calendar
import "../sidebarRight/calendar/calendar_layout.js" as CalendarLayout
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string monthMode: "month"
    readonly property string scheduleMode: "schedule"
    readonly property int monthGridDays: 42
    readonly property int scheduleDayCount: 61
    readonly property int headerSpacing: 6
    readonly property int headerBottomSpacing: 12
    readonly property int calendarRowSpacing: 12
    readonly property real agendaWidthFraction: 0.34

    spacing: root.headerBottomSpacing

    property bool fullscreen: false
    signal fullscreenToggled()

    // ============================
    // State
    // ============================
    readonly property string viewMode: viewTabs.currentIndex === 1 ? root.scheduleMode : root.monthMode
    property int monthShift: 0
    property date selectedDate: new Date()
    readonly property date today: new Date()
    readonly property date viewingDate: CalendarLayout.getDateInXMonthsTime(root.monthShift)
    readonly property date gridStart: root.mondayOnOrBefore(new Date(root.viewingDate.getFullYear(), root.viewingDate.getMonth(), 1))
    readonly property var monthDays: root.dateRange(root.gridStart, root.monthGridDays)
    readonly property var scheduleDays: root.dateRange(root.today, root.scheduleDayCount)
    readonly property var visibleDays: root.viewMode === root.scheduleMode ? root.scheduleDays : root.monthDays
    readonly property date firstVisibleDay: root.visibleDays[0]
    readonly property date lastVisibleDay: root.visibleDays[root.visibleDays.length - 1]

    readonly property var eventItems: CalendarSync.events.map(event => root.normalizeEvent(event))
    readonly property var dayIndex: root.buildDayIndex(root.eventItems, root.firstVisibleDay, root.lastVisibleDay)
    readonly property var selectedDay: root.dayEntry(root.selectedDate)
    readonly property var scheduleGroups: root.scheduleDays.map(day => root.dayGroup(day)).filter(group => group.items.length > 0)

    // ============================
    // Helpers
    // ============================
    function addDays(date, count) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate() + count)
    }

    function startOfDay(date) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate())
    }

    function mondayOnOrBefore(date) {
        return root.addDays(date, -((date.getDay() + 6) % 7))
    }

    function dateRange(start, count) {
        const days = []
        for (let i = 0; i < count; i++) days.push(root.addDays(start, i))
        return days
    }

    function isSameDay(first, second) {
        return PcUsage.dayKey(first) === PcUsage.dayKey(second)
    }

    function laterOf(first, second) {
        return first > second ? first : second
    }

    function earlierOf(first, second) {
        return first < second ? first : second
    }

    function isValidDate(date) {
        return date instanceof Date && !isNaN(date.getTime())
    }

    function loadVisibleRange() {
        if (!root.isValidDate(root.firstVisibleDay) || !root.isValidDate(root.lastVisibleDay)) return
        CalendarSync.loadRange(root.firstVisibleDay, root.lastVisibleDay)
    }

    // Date-only text is a local day; plain Date() reads it as UTC.
    function parseIso(text) {
        if (text.length === 10) {
            const parts = text.split("-").map(Number)
            return new Date(parts[0], parts[1] - 1, parts[2])
        }
        return new Date(text)
    }

    function normalizeEvent(event) {
        const start = root.parseIso(event.start)
        const end = root.parseIso(event.end)
        return {
            kind: "event",
            uid: event.uid,
            source: event.source,
            summary: event.summary,
            start: start,
            end: end,
            allDay: event.allDay,
            firstDay: root.startOfDay(start),
            lastDay: root.startOfDay(root.lastMomentOf(start, end))
        }
    }

    function lastMomentOf(start, end) {
        return end > start ? new Date(end - 1) : start
    }

    function daysCovered(start, end, firstDay, lastDay) {
        const first = root.laterOf(root.startOfDay(start), firstDay)
        const last = root.earlierOf(root.startOfDay(root.lastMomentOf(start, end)), lastDay)
        const days = []
        for (let day = first; day <= last; day = root.addDays(day, 1)) days.push(day)
        return days
    }

    function addToDays(index, item, days) {
        for (const day of days) {
            const key = PcUsage.dayKey(day)
            if (!index[key]) index[key] = root.emptyEntry()
            index[key].events.push(item)
        }
    }

    function buildDayIndex(eventItems, firstDay, lastDay) {
        const index = {}
        for (const item of eventItems) {
            root.addToDays(index, item, root.daysCovered(item.start, item.end, firstDay, lastDay))
        }
        Object.values(index).forEach(entry => entry.events.sort((first, second) => first.start - second.start))
        return index
    }

    function emptyEntry() {
        return { events: [] }
    }

    function dayEntry(day) {
        return root.dayIndex[PcUsage.dayKey(day)] ?? root.emptyEntry()
    }

    function dayGroup(day) {
        return { date: day, items: root.dayEntry(day).events }
    }

    // ============================
    // Header
    // ============================
    RowLayout {
        visible: !CalendarSync.notConnected
        Layout.fillWidth: true
        spacing: root.headerSpacing

        UnderlineTabBar {
            id: viewTabs
            showNames: true
            tabs: [{ name: Translation.tr("Month"), icon: "calendar_month" }, { name: Translation.tr("Schedule"), icon: "view_agenda" }]
        }
        Item { Layout.fillWidth: true }

        CalendarHeaderButton {
            visible: root.viewMode === root.monthMode
            buttonText: `${root.monthShift != 0 ? "• " : ""}${root.viewingDate.toLocaleDateString(Qt.locale(), "MMMM yyyy")}`
            tooltipText: root.monthShift === 0 ? "" : Translation.tr("Jump to current month")
            downAction: () => {
                root.monthShift = 0;
            }
        }
        CalendarHeaderButton {
            visible: root.viewMode === root.monthMode
            forceCircle: true
            downAction: () => {
                root.monthShift--;
            }
            contentItem: MaterialSymbol {
                text: "chevron_left"
                iconSize: Appearance.font.pixelSize.larger
                horizontalAlignment: Text.AlignHCenter
                color: Appearance.colors.colOnLayer1
            }
        }
        CalendarHeaderButton {
            visible: root.viewMode === root.monthMode
            forceCircle: true
            downAction: () => {
                root.monthShift++;
            }
            contentItem: MaterialSymbol {
                text: "chevron_right"
                iconSize: Appearance.font.pixelSize.larger
                horizontalAlignment: Text.AlignHCenter
                color: Appearance.colors.colOnLayer1
            }
        }
        CalendarHeaderButton {
            forceCircle: true
            enabled: !CalendarSync.syncing
            tooltipText: CalendarSync.problem || Translation.tr("Reload")
            downAction: () => CalendarSync.sync()
            contentItem: MaterialSymbol {
                id: reloadIcon
                text: "refresh"
                iconSize: Appearance.font.pixelSize.larger
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Appearance.colors.colOnLayer1
                RotationAnimation on rotation {
                    running: CalendarSync.syncing
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: 1100
                    onStopped: reloadIcon.rotation = 0
                }
            }
        }
        CalendarHeaderButton {
            forceCircle: true
            tooltipText: root.fullscreen ? Translation.tr("Exit full screen") : Translation.tr("Full screen")
            downAction: () => root.fullscreenToggled()
            contentItem: MaterialSymbol {
                text: root.fullscreen ? "close_fullscreen" : "open_in_full"
                iconSize: Appearance.font.pixelSize.larger
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Appearance.colors.colOnLayer1
            }
        }
    }

    // ============================
    // Views
    // ============================
    FadingTabStack {
        visible: !CalendarSync.notConnected
        Layout.fillWidth: true
        Layout.fillHeight: true
        targetIndex: viewTabs.currentIndex

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.calendarRowSpacing

            SystemCenterCalendar {
                Layout.fillWidth: true
                Layout.fillHeight: true
                days: root.monthDays
                viewingDate: root.viewingDate
                today: root.today
                selectedDate: root.selectedDate
                items: root.eventItems
                onDayPicked: day => root.selectedDate = day
            }
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Appearance.colors.colOutlineVariant
            }
            SystemCenterAgenda {
                Layout.preferredWidth: root.width * root.agendaWidthFraction
                Layout.maximumWidth: root.width * root.agendaWidthFraction
                Layout.fillHeight: true
                day: root.selectedDate
                events: root.selectedDay.events
            }
        }

        SystemCenterSchedule {
            Layout.fillWidth: true
            Layout.fillHeight: true
            groups: root.scheduleGroups
        }
    }

    SystemCenterNotConnected {
        visible: CalendarSync.notConnected
        Layout.fillWidth: true
        Layout.fillHeight: true
    }

    Component.onCompleted: root.loadVisibleRange()
    onViewModeChanged: root.loadVisibleRange()
    onMonthShiftChanged: root.loadVisibleRange()
}
