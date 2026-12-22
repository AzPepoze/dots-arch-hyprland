import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

/**
 * Google Tasks from CalendarSync: open and done sub-tabs, add field, retry on error.
 */
Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int fabSize: 48
    readonly property int fabMargins: 14
    readonly property int rowPadding: 8
    readonly property string dueFormat: "d MMM"
    readonly property int listBottomMargin: root.fabSize + root.fabMargins * 2

    // ============================
    // State
    // ============================
    property bool showAddField: false
    readonly property var openTasks: CalendarSync.tasks.filter(task => !task.done)
    readonly property var doneTasks: CalendarSync.tasks.filter(task => task.done)
    readonly property var tabs: [
        { icon: "checklist", name: Translation.tr("To do"), badge: root.openTasks.length },
        { icon: "check_circle", name: Translation.tr("Done"), badge: root.doneTasks.length }
    ]

    // ============================
    // Helpers
    // ============================
    function dueDate(due) {
        if (due.length !== 10) return new Date(due)
        const parts = due.split("-").map(Number)
        return new Date(parts[0], parts[1] - 1, parts[2])
    }

    function formatDue(due) {
        return Qt.formatDate(root.dueDate(due), root.dueFormat)
    }

    // ============================
    // Main logic
    // ============================
    function submitTask(text) {
        const summary = text.trim()
        if (summary.length > 0) CalendarSync.addTask(summary)
        root.showAddField = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        UnderlineTabBar {
            id: tabBar
            visible: !CalendarSync.notConnected
            showNames: true
            tabs: root.tabs
        }

        RowLayout {
            visible: CalendarSync.error !== "" && !CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.topMargin: 10
            spacing: 8

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colError
                text: CalendarSync.error
            }
            DialogButton {
                buttonText: Translation.tr("Retry")
                onClicked: CalendarSync.retry()
            }
        }

        SystemCenterNotConnected {
            compact: true
            visible: CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 10
        }

        TextField {
            id: addInput
            visible: root.showAddField && !CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.topMargin: 10
            padding: 10
            color: activeFocus ? Appearance.m3colors.m3onSurface : Appearance.m3colors.m3onSurfaceVariant
            renderType: Text.NativeRendering
            selectedTextColor: Appearance.m3colors.m3onSecondaryContainer
            selectionColor: Appearance.colors.colSecondaryContainer
            placeholderText: Translation.tr("Task description")
            placeholderTextColor: Appearance.m3colors.m3outline
            onVisibleChanged: {
                if (visible) forceActiveFocus()
                else text = ""
            }
            onAccepted: root.submitTask(text)
            Keys.onEscapePressed: root.showAddField = false

            background: Rectangle {
                anchors.fill: parent
                radius: Appearance.rounding.verysmall
                border.width: 2
                border.color: addInput.activeFocus ? Appearance.colors.colPrimary : Appearance.m3colors.m3outline
                color: "transparent"
            }
        }

        FadingTabStack {
            visible: !CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 10
            targetIndex: tabBar.currentIndex

            TaskPage {
                tasks: root.openTasks
                emptyIcon: "check_circle"
                emptyText: Translation.tr("Nothing to do")
            }
            TaskPage {
                tasks: root.doneTasks
                emptyIcon: "checklist"
                emptyText: Translation.tr("Nothing done yet")
            }
        }
    }

    // + FAB
    StyledRectangularShadow {
        target: fabButton
        radius: fabButton.buttonRadius
        blur: 0.6 * Appearance.sizes.elevationMargin
    }
    FloatingActionButton {
        id: fabButton
        visible: !CalendarSync.notConnected
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: root.fabMargins
        anchors.bottomMargin: root.fabMargins

        onClicked: root.showAddField = true
        iconText: "add"
    }

    // ============================
    // Task page
    // ============================
    component TaskPage: Item {
        id: page
        required property var tasks
        required property string emptyIcon
        required property string emptyText

        StyledListView {
            anchors.fill: parent
            bottomMargin: root.listBottomMargin
            animateAppearance: false
            model: ScriptModel {
                values: page.tasks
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
            visible: page.tasks.length === 0

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 5

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    visible: !CalendarSync.loading
                    iconSize: 55
                    color: Appearance.m3colors.m3outline
                    text: page.emptyIcon
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.m3colors.m3outline
                    text: CalendarSync.loading ? Translation.tr("Loading…") : page.emptyText
                }
            }
        }
    }
}
