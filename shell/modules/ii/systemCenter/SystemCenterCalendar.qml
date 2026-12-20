import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import "../sidebarRight/calendar/calendar_layout.js" as CalendarLayout
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var days
    required property date viewingDate
    required property date today
    required property date selectedDate
    required property var items

    readonly property int columns: 7
    readonly property int weekRows: 6
    readonly property int gridSpacing: 5
    readonly property int weekdayRowHeight: 22
    readonly property int selectedRingWidth: 2
    readonly property int cellPadding: 4
    readonly property int laneHeight: 18
    readonly property int laneSpacing: 2
    readonly property int laneRadius: 4
    readonly property int laneTextMargin: 4
    readonly property int dayCircleSize: 28
    readonly property real otherMonthOpacity: 0.5
    readonly property int millisPerDay: 86400000
    readonly property real cellWidth: (root.width - root.gridSpacing * (root.columns - 1)) / root.columns
    readonly property real cellHeight: (root.height - root.weekdayRowHeight - root.gridSpacing * root.weekRows) / root.weekRows
    readonly property real lanesTop: root.cellPadding + root.dayCircleSize + root.laneSpacing

    signal dayPicked(date day)

    // ============================
    // Helpers
    // ============================
    function isSameDay(first, second) {
        return PcUsage.dayKey(first) === PcUsage.dayKey(second)
    }

    function dayNumber(date) {
        return Math.round(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / root.millisPerDay)
    }

    function weekDaysOf(weekIndex) {
        return root.days.slice(weekIndex * root.columns, (weekIndex + 1) * root.columns)
    }

    function columnX(col) {
        return col * (root.cellWidth + root.gridSpacing)
    }

    function spanWidth(startCol, endCol) {
        return (endCol - startCol + 1) * root.cellWidth + (endCol - startCol) * root.gridSpacing
    }

    function weekRowHeight(laneCount) {
        return Math.max(root.cellHeight, root.lanesTop + laneCount * (root.laneHeight + root.laneSpacing) + root.cellPadding)
    }

    function emptyWeekFlags() {
        return Array(root.columns).fill(false)
    }

    function spanOverlaps(flags, span) {
        for (let col = span.startCol; col <= span.endCol; col++) {
            if (flags[col]) return true
        }
        return false
    }

    function markSpan(flags, span) {
        for (let col = span.startCol; col <= span.endCol; col++) flags[col] = true
    }

    function firstFreeLane(occupied, span) {
        let lane = 0
        while (lane < occupied.length && root.spanOverlaps(occupied[lane], span)) lane++
        if (lane === occupied.length) occupied.push(root.emptyWeekFlags())
        return lane
    }

    function spanInWeek(item, weekFirstNumber) {
        const firstIndex = root.dayNumber(item.firstDay) - weekFirstNumber
        const lastIndex = root.dayNumber(item.lastDay) - weekFirstNumber
        return {
            item: item,
            startCol: Math.max(0, firstIndex),
            endCol: Math.min(root.columns - 1, lastIndex),
            continuesBefore: firstIndex < 0,
            continuesAfter: lastIndex > root.columns - 1
        }
    }

    function byStartThenLength(first, second) {
        const startOrder = first.startCol - second.startCol
        if (startOrder !== 0) return startOrder
        return (second.endCol - second.startCol) - (first.endCol - first.startCol)
    }

    // Lanes per week row: each span takes the first free lane over its columns, so every event gets a bar.
    function layoutWeek(weekDays) {
        const weekFirstNumber = root.dayNumber(weekDays[0])
        const spans = root.items
            .map(item => root.spanInWeek(item, weekFirstNumber))
            .filter(span => span.endCol >= span.startCol)
            .sort(root.byStartThenLength)
        const occupied = []
        const bars = []
        for (const span of spans) {
            const lane = root.firstFreeLane(occupied, span)
            root.markSpan(occupied[lane], span)
            span.lane = lane
            bars.push(span)
        }
        return { bars: bars, laneCount: occupied.length }
    }

    function weekAt(weekIndex) {
        const weekDays = root.weekDaysOf(weekIndex)
        const layout = root.layoutWeek(weekDays)
        return { days: weekDays, bars: layout.bars, laneCount: layout.laneCount }
    }

    readonly property var weeks: Array.from({ length: root.weekRows }, (_, weekIndex) => root.weekAt(weekIndex))

    // ============================
    // Grid
    // ============================
    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: root.gridSpacing

        Row {
            width: root.width
            height: root.weekdayRowHeight
            spacing: root.gridSpacing

            Repeater {
                model: CalendarLayout.weekDays
                delegate: StyledText {
                    required property var modelData
                    width: root.cellWidth
                    height: root.weekdayRowHeight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colSubtext
                    text: Translation.tr(modelData.day)
                }
            }
        }

        StyledFlickable {
            id: weeksFlickable
            width: root.width
            height: root.height - root.weekdayRowHeight - root.gridSpacing
            contentWidth: root.width
            contentHeight: weekColumn.height
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: weekColumn
                width: root.width
                spacing: root.gridSpacing

                Repeater {
                    model: root.weeks
                    delegate: Item {
                        id: weekRow
                        required property var modelData

                        width: root.width
                        height: root.weekRowHeight(weekRow.modelData.laneCount)

                        Repeater {
                            model: weekRow.modelData.days
                            delegate: RippleButton {
                                id: cell
                                required property int index
                                required property var modelData
                                readonly property date cellDate: cell.modelData
                                readonly property bool inMonth: cell.cellDate.getMonth() === root.viewingDate.getMonth()
                                readonly property bool isToday: root.isSameDay(cell.cellDate, root.today)
                                readonly property bool isSelected: cell.inMonth && root.isSameDay(cell.cellDate, root.selectedDate)
                                readonly property color dayNumberColor: cell.isToday ? Appearance.m3colors.m3onPrimary : (cell.inMonth ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext)

                                x: root.columnX(cell.index)
                                width: root.cellWidth
                                height: weekRow.height
                                enabled: cell.inMonth
                                padding: 0
                                buttonRadius: Appearance.rounding.small
                                downAction: () => {
                                    root.dayPicked(cell.cellDate);
                                }
                                contentItem: Item {
                                    Rectangle {
                                        anchors.fill: parent
                                        visible: cell.isSelected
                                        color: "transparent"
                                        radius: cell.buttonRadius
                                        border.width: root.selectedRingWidth
                                        border.color: Appearance.colors.colPrimary
                                    }
                                    ColumnLayout {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.margins: root.cellPadding

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.dayCircleSize
                                            spacing: 0

                                            Item {
                                                Layout.preferredWidth: root.dayCircleSize
                                                Layout.preferredHeight: root.dayCircleSize
                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: cell.isToday
                                                    radius: width / 2
                                                    color: Appearance.colors.colPrimary
                                                }
                                                StyledText {
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    font.pixelSize: Appearance.font.pixelSize.normal
                                                    font.weight: Font.DemiBold
                                                    color: cell.dayNumberColor
                                                    opacity: cell.inMonth ? 1 : root.otherMonthOpacity
                                                    text: cell.cellDate.getDate()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: weekRow.modelData.bars
                            delegate: Item {
                                id: bar
                                required property var modelData
                                readonly property var entry: bar.modelData.item
                                readonly property var swatch: SystemCenterItemColor.colorFor(bar.entry.summary)
                                readonly property real leftInset: bar.modelData.continuesBefore ? 0 : root.cellPadding
                                readonly property real rightInset: bar.modelData.continuesAfter ? 0 : root.cellPadding

                                x: root.columnX(bar.modelData.startCol) + bar.leftInset
                                y: root.lanesTop + bar.modelData.lane * (root.laneHeight + root.laneSpacing)
                                width: root.spanWidth(bar.modelData.startCol, bar.modelData.endCol) - bar.leftInset - bar.rightInset
                                height: root.laneHeight

                                Rectangle {
                                    anchors.fill: parent
                                    radius: root.laneRadius
                                    color: bar.swatch.fill
                                }
                                Rectangle {
                                    visible: bar.modelData.continuesBefore
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: root.laneRadius
                                    color: bar.swatch.fill
                                }
                                Rectangle {
                                    visible: bar.modelData.continuesAfter
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: root.laneRadius
                                    color: bar.swatch.fill
                                }
                                StyledText {
                                    anchors.fill: parent
                                    anchors.leftMargin: root.laneTextMargin
                                    anchors.rightMargin: root.laneTextMargin
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: bar.swatch.text
                                    text: bar.entry.summary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
