import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    // ============================
    // Config
    // ============================
    property date day: new Date()
    property var events: []

    readonly property int headerSpacing: 6
    readonly property int rowSpacing: 8
    readonly property int eventSpacing: 2

    readonly property string dayKey: PcUsage.dayKey(root.day)
    readonly property int dayMinutes: PcUsage.days[root.dayKey] ?? 0
    readonly property string dayMinutesText: root.minutesText(root.dayMinutes)

    spacing: root.headerSpacing

    // ============================
    // Helpers
    // ============================
    function eventTimeText(event) {
        if (event.allDay) return Translation.tr("All day")
        return Qt.formatTime(event.start, "HH:mm")
    }

    function swatchOf(event) {
        return SystemCenterItemColor.colorFor(event.summary)
    }

    function minutesText(minutes) {
        const hours = Math.floor(minutes / 60)
        const rest = minutes % 60
        return Translation.tr("%1h %2m on PC").arg(hours).arg(rest)
    }

    // ============================
    // Header
    // ============================
    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.large
        font.weight: Font.Bold
        color: Appearance.colors.colOnLayer1
        text: root.day.toLocaleDateString(Qt.locale(), "ddd d MMM")
    }

    SystemCenterScroll {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // ============================
        // Events
        // ============================
        StyledText {
            visible: root.events.length === 0
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: Translation.tr("No events")
        }
        Repeater {
            model: root.events
            delegate: RowLayout {
                id: eventRow
                required property var modelData
                readonly property var swatch: root.swatchOf(eventRow.modelData)
                Layout.fillWidth: true
                spacing: root.rowSpacing

                Rectangle {
                    Layout.preferredWidth: SystemCenterItemColor.barWidth
                    Layout.preferredHeight: eventText.implicitHeight
                    color: eventRow.swatch.fill
                }
                ColumnLayout {
                    id: eventText
                    Layout.fillWidth: true
                    spacing: root.eventSpacing

                    StyledText {
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colPrimary
                        text: root.eventTimeText(eventRow.modelData)
                    }
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colOnLayer1
                        text: eventRow.modelData.summary
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        // ============================
        // PC time
        // ============================
        RowLayout {
            Layout.fillWidth: true
            visible: root.dayMinutes > 0
            spacing: 6

            MaterialSymbol {
                text: "schedule"
                iconSize: 20
                color: Appearance.colors.colSubtext
            }
            StyledText {
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: root.dayMinutesText
            }
        }
    }
}
