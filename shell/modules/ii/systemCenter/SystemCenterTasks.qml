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
        { icon: "checklist", name: Translation.tr("To do") },
        { icon: "check_circle", name: Translation.tr("Done") }
    ]
    readonly property int currentTab: tabBar.currentIndex
    readonly property var shownTasks: root.currentTab === 0 ? root.openTasks : root.doneTasks
    readonly property bool listEmpty: root.shownTasks.length === 0
    readonly property string placeholderIcon: root.currentTab === 0 ? "check_circle" : "checklist"
    readonly property string placeholderText: {
        if (CalendarSync.loading) return Translation.tr("Loading…")
        return root.currentTab === 0 ? Translation.tr("Nothing to do") : Translation.tr("Nothing done yet")
    }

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

    function tabCount(index) {
        return index === 0 ? root.openTasks.length : root.doneTasks.length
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

        SecondaryTabBar {
            id: tabBar
            visible: !CalendarSync.notConnected
            currentIndex: 0

            Repeater {
                model: root.tabs
                delegate: SecondaryTabButton {
                    required property var modelData
                    required property int index
                    buttonText: `${modelData.name} (${root.tabCount(index)})`
                    buttonIcon: modelData.icon
                }
            }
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

        Item {
            id: listArea
            visible: !CalendarSync.notConnected
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 10

            StyledListView {
                id: listView
                anchors.fill: parent
                bottomMargin: root.listBottomMargin
                animateAppearance: false
                // Switching To do/Done swaps the whole list; the shared remove/displace
                // transitions get interrupted and leave stale rows behind.
                add: null
                addDisplaced: null
                displaced: null
                move: null
                moveDisplaced: null
                remove: null
                removeDisplaced: null
                model: ScriptModel {
                    values: root.shownTasks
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
                visible: root.listEmpty

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 5

                    MaterialSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !CalendarSync.loading
                        iconSize: 55
                        color: Appearance.m3colors.m3outline
                        text: root.placeholderIcon
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: Appearance.m3colors.m3outline
                        text: root.placeholderText
                    }
                }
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
