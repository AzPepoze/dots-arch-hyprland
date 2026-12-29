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
    required property var groups

    readonly property int dateColumnWidth: 110
    readonly property int timeColumnWidth: 70
    readonly property int columnSpacing: 8
    readonly property int rowSpacing: 6
    readonly property int dayPadding: 10

    spacing: 0

    // ============================
    // Helpers
    // ============================
    function timeText(entry) {
        if (entry.allDay) return Translation.tr("All day")
        return Qt.formatTime(entry.start, "HH:mm")
    }

    function swatchOf(entry) {
        return SystemCenterItemColor.colorFor(entry.summary)
    }

    // ============================
    // Days
    // ============================
    SystemCenterScroll {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Repeater {
            model: root.groups
            delegate: ColumnLayout {
                id: day
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: root.dayPadding

                Rectangle {
                    visible: day.index > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Appearance.colors.colOutlineVariant
                }

                RowLayout {
                    id: dayRow
                    Layout.fillWidth: true
                    spacing: root.columnSpacing

                    StyledText {
                        Layout.preferredWidth: root.dateColumnWidth
                        Layout.alignment: Qt.AlignTop
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                        text: Qt.formatDate(day.modelData.date, "ddd d MMM")
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.rowSpacing

                        // ============================
                        // Items
                        // ============================
                        Repeater {
                            model: day.modelData.items
                            delegate: RowLayout {
                                id: itemRow
                                required property var modelData
                                readonly property var swatch: root.swatchOf(itemRow.modelData)
                                Layout.fillWidth: true
                                spacing: root.columnSpacing

                                Rectangle {
                                    Layout.preferredWidth: SystemCenterItemColor.barWidth
                                    Layout.fillHeight: true
                                    color: itemRow.swatch.fill
                                }
                                StyledText {
                                    Layout.preferredWidth: root.timeColumnWidth
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    color: Appearance.colors.colPrimary
                                    text: root.timeText(itemRow.modelData)
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    color: Appearance.colors.colOnLayer1
                                    text: itemRow.modelData.summary
                                }
                                StyledText {
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    color: Appearance.colors.colSubtext
                                    text: itemRow.modelData.source
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
