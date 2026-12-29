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
            visible: CalendarSync.problem !== "" && !CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.topMargin: 10
            spacing: 8

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colError
                text: CalendarSync.problem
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

            SystemCenterTaskPage {
                listBottomMargin: root.listBottomMargin
                tasks: root.openTasks
                failed: CalendarSync.error !== ""
                emptyIcon: "check_circle"
                emptyText: Translation.tr("Nothing to do")
            }
            SystemCenterTaskPage {
                listBottomMargin: root.listBottomMargin
                tasks: root.doneTasks
                failed: CalendarSync.error !== ""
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
}
