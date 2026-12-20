import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    readonly property int weeks: 53
    readonly property int daysPerWeek: 7
    readonly property int cellSpacing: 2
    readonly property real cellSize: (grid.width - root.cellSpacing * (root.weeks - 1)) / root.weeks
    readonly property var levelHours: [3, 6, 9]
    readonly property var levelColors: [
        Appearance.colors.colLayer2,
        Appearance.colors.colPrimaryContainer,
        ColorUtils.mix(Appearance.colors.colPrimaryContainer, Appearance.colors.colPrimary, 0.33),
        ColorUtils.mix(Appearance.colors.colPrimaryContainer, Appearance.colors.colPrimary, 0.66),
        Appearance.colors.colPrimary
    ]
    readonly property var today: new Date()
    readonly property date startMonday: {
        const mondayOffset = (today.getDay() + 6) % 7
        return new Date(today.getFullYear(), today.getMonth(), today.getDate() - mondayOffset - (weeks - 1) * daysPerWeek)
    }

    spacing: 8

    // ============================
    // Helpers
    // ============================
    function cellDate(week, day) {
        return new Date(root.startMonday.getFullYear(), root.startMonday.getMonth(), root.startMonday.getDate() + week * root.daysPerWeek + day)
    }

    function levelFor(hours) {
        if (hours <= 0) return 0
        return root.levelHours.filter(limit => hours >= limit).length + 1
    }

    function monthChanged(week) {
        if (week === 0) return true
        return root.cellDate(week, 0).getMonth() !== root.cellDate(week - 1, 0).getMonth()
    }

    // ============================
    // Months
    // ============================
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: monthRow.implicitHeight

        Row {
            id: monthRow
            spacing: root.cellSpacing

            Repeater {
                model: root.weeks
                delegate: Item {
                    required property int index
                    width: root.cellSize
                    height: monthLabel.implicitHeight

                    StyledText {
                        id: monthLabel
                        visible: root.monthChanged(parent.index)
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: Qt.formatDate(root.cellDate(parent.index, 0), "MMM")
                    }
                }
            }
        }
    }

    // ============================
    // Grid
    // ============================
    Grid {
        id: grid
        Layout.fillWidth: true
        rows: root.daysPerWeek
        columns: root.weeks
        spacing: root.cellSpacing

        Repeater {
            model: root.weeks * root.daysPerWeek
            delegate: Rectangle {
                id: cell
                required property int index
                readonly property int week: index % root.weeks
                readonly property int day: Math.floor(index / root.weeks)
                readonly property date day0: root.cellDate(week, day)
                readonly property real hours: PcUsage.dayHours(day0)

                width: root.cellSize
                height: root.cellSize
                radius: 2
                color: root.levelColors[root.levelFor(hours)]

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    hoverEnabled: true

                    StyledToolTip {
                        text: `${cell.hours.toFixed(1)} h`
                        extraVisibleCondition: hoverArea.containsMouse
                    }
                }
            }
        }
    }
}
