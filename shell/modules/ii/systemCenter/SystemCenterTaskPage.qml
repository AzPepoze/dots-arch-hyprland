import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

/**
 * One list of Google Tasks, with a placeholder when it is empty.
 */
Item {
    id: root
    required property var tasks
    required property string emptyIcon
    required property string emptyText
    property bool failed: false
    property int listBottomMargin: 0
    readonly property int rowPadding: 8
    readonly property string dueFormat: "d MMM"

    function dueDate(due) {
        if (due.length !== 10) return new Date(due)
        const parts = due.split("-").map(Number)
        return new Date(parts[0], parts[1] - 1, parts[2])
    }

    function formatDue(due) {
        return Qt.formatDate(root.dueDate(due), root.dueFormat)
    }

    StyledListView {
        anchors.fill: parent
        bottomMargin: root.listBottomMargin
        animateAppearance: false
        model: ScriptModel {
            values: root.tasks
        }

        delegate: Rectangle {
            id: taskRow
            required property var modelData

            width: ListView.view.width
            implicitHeight: rowLayout.implicitHeight + root.rowPadding * 2
            color: Appearance.colors.colLayer2
            radius: Appearance.rounding.small

            RowLayout {
                id: rowLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.rowPadding + 2
                anchors.rightMargin: root.rowPadding
                spacing: 8

                MaterialSymbol {
                    text: taskRow.modelData.done ? "check_box" : "check_box_outline_blank"
                    iconSize: Appearance.font.pixelSize.larger
                    color: taskRow.modelData.done ? Appearance.colors.colSubtext : Appearance.colors.colOnLayer1

                    MouseArea {
                        anchors.fill: parent
                        enabled: !taskRow.modelData.done
                        cursorShape: Qt.PointingHandCursor
                        onClicked: CalendarSync.completeTask(taskRow.modelData.source_uid, taskRow.modelData.uid)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: Appearance.colors.colOnLayer1
                        text: taskRow.modelData.summary
                    }
                    StyledText {
                        visible: Boolean(taskRow.modelData.due)
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: taskRow.modelData.due ? root.formatDue(taskRow.modelData.due) : ""
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.bottomMargin: root.listBottomMargin
        visible: root.tasks.length === 0 && !root.failed

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 5

            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                visible: !CalendarSync.loading
                iconSize: 55
                color: Appearance.m3colors.m3outline
                text: root.emptyIcon
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Appearance.font.pixelSize.normal
                color: Appearance.m3colors.m3outline
                text: CalendarSync.loading ? Translation.tr("Loading…") : root.emptyText
            }
        }
    }
}
