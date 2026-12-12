import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root
    configEntryName: "todo"
    hoverEnabled: true

    readonly property real cardWidth: 276
    readonly property real cardHeight: 120
    readonly property real cardSpacing: 12

    implicitWidth: root.cardWidth
    implicitHeight: root.cardHeight * 2 + root.cardSpacing

    property string mode: "list" // "list" | "edit"
    property string editingText: ""
    readonly property var sortedTasks: {
        const entries = Todo.list.map((task, sourceIndex) => ({ task, sourceIndex }))
        const open = entries.filter(entry => !entry.task.done)
        const done = entries.filter(entry => entry.task.done)
        return open.concat(done)
    }
    readonly property bool hasDoneTasks: Todo.list.some(task => task.done)
    onModeChanged: GlobalStates.desktopWidgetKeyboardFocus = (mode === "edit")

    function toggleFlip() { cardWrapper.flip() }

    function openNewTask() {
        root.editingText = ""
        toggleFlip()
    }

    function saveAndBack() {
        if (root.editingText.trim().length > 0) {
            Todo.addTask(root.editingText.trim())
        }
        toggleFlip()
    }

    FlipCard {
        id: cardWrapper
        anchors.fill: parent
        onFlipped: root.mode = (root.mode === "list" ? "edit" : "list")

        WidgetCard {
            id: contentRect
            anchors.fill: parent
            widget: root

            // List
            ColumnLayout {
                id: listPage
                anchors { fill: parent; margins: 12 }
                spacing: 10
                visible: root.mode === "list"

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        Layout.topMargin: -4
                        Layout.leftMargin: 8
                        font.pixelSize: Appearance.font.pixelSize.huge
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnPrimaryContainer
                        text: "To-Do"
                    }
                    Item { Layout.fillWidth: true }

                    ToolbarPairedFab {
                        Layout.alignment: Qt.AlignVCenter
                        visible: root.hasDoneTasks
                        baseSize: 38
                        iconText: "clear_all"
                        onClicked: Todo.clearDone()
                    }

                    ToolbarPairedFab {
                        Layout.rightMargin: 4
                        Layout.alignment: Qt.AlignVCenter
                        baseSize: 38
                        iconText: "add"
                        onClicked: root.openNewTask()
                    }
                }

                StyledListView {
                    id: todoListView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.sortedTasks

                    delegate: SwipeDelegate {
                        id: taskCard
                        required property var modelData
                        required property int index
                        readonly property var task: modelData.task
                        readonly property int sourceIndex: modelData.sourceIndex

                        width: todoListView.width
                        implicitHeight: 55
                        padding: 0
                        background: null
                        clip: true

                        property color bg: {
                            const cyclePos = index % 3
                            if (cyclePos === 0) return Appearance.colors.colTertiary
                            if (cyclePos === 1) return Appearance.colors.colSecondary
                            return Appearance.colors.colPrimary
                        }
                        property color fg: {
                            const cyclePos = index % 3
                            if (cyclePos === 0) return Appearance.colors.colOnTertiary
                            if (cyclePos === 1) return Appearance.colors.colOnSecondary
                            return Appearance.colors.colOnPrimary
                        }

                        contentItem: Rectangle {
                            radius: Appearance.rounding.normal
                            color: taskCard.bg
                            width: parent.width - Math.abs(taskCard.swipe.position) * 6
                            opacity: taskCard.task.done ? 0.6 : 1

                            RowLayout {
                                anchors {
                                    left: parent.left; right: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 4; rightMargin: 12
                                }
                                spacing: 4

                                Rectangle {
                                    Layout.leftMargin: 8
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: Appearance.rounding.full
                                    color: taskCard.task.done
                                        ? ColorUtils.transparentize(taskCard.fg, 0.8)
                                        : "transparent"
                                    border.width: 2
                                    border.color: taskCard.fg

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        visible: taskCard.task.done
                                        text: "check"
                                        iconSize: Appearance.font.pixelSize.normal
                                        color: taskCard.fg
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (taskCard.task.done)
                                                Todo.markUnfinished(taskCard.sourceIndex)
                                            else
                                                Todo.markDone(taskCard.sourceIndex)
                                        }
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: taskCard.fg
                                    text: taskCard.task.content
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.strikeout: taskCard.task.done
                                }
                            }
                        }

                        swipe.right: Rectangle {
                            width: 64
                            anchors.right: parent.right
                            height: parent.height
                            radius: Appearance.rounding.normal
                            color: Appearance.colors.colError

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "delete"
                                iconSize: Appearance.font.pixelSize.larger
                                color: Appearance.colors.colOnError
                            }

                            SwipeDelegate.onClicked: Todo.deleteItem(taskCard.sourceIndex)
                        }
                    }
                }
            }

            // Edit
            ColumnLayout {
                id: editPage
                anchors { fill: parent; margins: 12 }
                spacing: 10
                visible: root.mode === "edit"

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        radius: Appearance.rounding.full
                        color: "transparent"
                        implicitWidth: 28; implicitHeight: 28
                        MaterialSymbol {
                            anchors.centerIn: parent
                            iconSize: Appearance.font.pixelSize.normal
                            text: "arrow_back"
                            color: Appearance.colors.colOnPrimaryContainer
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleFlip()
                        }
                    }
                    Item { Layout.fillWidth: true }

                    ToolbarPairedFab {
                        Layout.rightMargin: 4
                        Layout.alignment: Qt.AlignVCenter
                        baseSize: 38
                        iconText: "save"
                        onClicked: root.saveAndBack()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colSurfaceContainerLow

                    TextArea {
                        id: editTextArea
                        ContextMenu.menu: StyledTextEditMenu { editor: editTextArea }
                        anchors.fill: parent
                        anchors.margins: 8
                        text: root.editingText
                        wrapMode: TextArea.Wrap
                        placeholderText: "Type your task..."
                        color: Appearance.colors.colOnLayer0
                        background: null
                        onTextChanged: root.editingText = text
                    }
                }
            }
        }
    }
}