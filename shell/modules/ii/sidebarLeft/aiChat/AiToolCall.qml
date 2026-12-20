import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/**
 * One tool call of an assistant reply: status, name, short arguments, and the output when expanded.
 */
Rectangle {
    id: root
    property var toolCall
    property var messageData

    property bool expanded: false
    property real maxOutputHeight: 200
    property real rowSpacing: 6
    property real rowPadding: 6
    readonly property int spinDuration: 1000
    readonly property var statusIcons: ({
        "running": "progress_activity",
        "waiting": "hourglass_empty",
        "done": "check_circle",
        "error": "error",
    })
    readonly property color statusColor: {
        if (toolCall?.status === "done") return Appearance.colors.colPrimary;
        if (toolCall?.status === "error") return Appearance.colors.colError;
        return Appearance.colors.colSubtext;
    }
    readonly property string argsSummary: JSON.stringify(toolCall?.args ?? {})

    Layout.fillWidth: true
    implicitHeight: rowColumn.implicitHeight + rowPadding * 2
    radius: Appearance.rounding.small
    color: Appearance.colors.colLayer2

    ColumnLayout {
        id: rowColumn
        anchors.fill: parent
        anchors.margins: root.rowPadding
        spacing: root.rowSpacing

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            spacing: root.rowSpacing

            Item {
                id: headerArea
                Layout.fillWidth: true
                implicitHeight: headerContent.implicitHeight

                TapHandler {
                    onTapped: root.expanded = !root.expanded
                }

                RowLayout {
                    id: headerContent
                    anchors.fill: parent
                    spacing: root.rowSpacing

                    MaterialSymbol {
                        id: statusIcon
                        text: root.statusIcons[root.toolCall?.status] ?? "help"
                        iconSize: Appearance.font.pixelSize.small
                        color: root.statusColor

                        NumberAnimation on rotation {
                            running: root.toolCall?.status === "running"
                            from: 0
                            to: 360
                            duration: root.spinDuration
                            loops: Animation.Infinite
                            onStopped: statusIcon.rotation = 0
                        }
                    }

                    StyledText {
                        id: toolName
                        Layout.alignment: Qt.AlignVCenter
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer2
                        text: root.toolCall?.name ?? ""
                    }

                    StyledText {
                        id: argsText
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colSubtext
                        text: root.argsSummary
                    }
                }
            }

            ApprovalButtons {
                visible: root.toolCall?.status === "waiting"
                onApproved: Ai.approveToolCall(root.messageData, root.toolCall)
                onRejected: Ai.rejectToolCall(root.messageData, root.toolCall)
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.expanded
            sourceComponent: ScrollView {
                id: outputScroll
                implicitHeight: Math.min(outputText.implicitHeight, root.maxOutputHeight)
                clip: true

                StyledText {
                    id: outputText
                    width: outputScroll.availableWidth
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer2
                    text: root.toolCall?.output ?? ""
                }
            }
        }
    }
}
