pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    function hide() {
        GlobalStates.notificationHistoryOpen = false;
    }

    function scrollColumns(delta) {
        const maxX = Math.max(0, columnsView.contentWidth - columnsView.width);
        columnsView.contentX = Math.max(0, Math.min(maxX, columnsView.contentX - delta));
    }

    function wheelDelta(event) {
        return event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
    }

    Loader {
        id: historyLoader
        active: GlobalStates.notificationHistoryOpen

        sourceComponent: PanelWindow {
            id: historyWindow
            visible: historyLoader.active

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "quickshell:notificationHistory"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle { // Dim background, click outside the content to close
                anchors.fill: parent
                color: Appearance.colors.colScrim

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.hide()
                }
            }

            Item { // Keyboard focus for Escape
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.hide()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                RowLayout { // Title row
                    Layout.fillWidth: true
                    spacing: 12

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Notification history")
                        font.pixelSize: Appearance.font.pixelSize.title
                        color: Appearance.colors.colOnLayer0
                    }

                    RippleButton {
                        implicitWidth: clearText.implicitWidth + 32
                        implicitHeight: 40
                        buttonRadius: Appearance.rounding.full
                        onClicked: Notifications.discardAllNotifications()

                        contentItem: StyledText {
                            id: clearText
                            anchors.centerIn: parent
                            text: Translation.tr("Clear all")
                            color: Appearance.colors.colOnLayer0
                        }
                    }

                    RippleButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        buttonRadius: Appearance.rounding.full
                        onClicked: root.hide()

                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Appearance.font.pixelSize.title
                            text: "close"
                        }
                    }
                }

                Item { // Columns area
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView { // One column per app, scrolls left and right
                        id: columnsView
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        spacing: 12
                        clip: true
                        model: ScriptModel {
                            values: Notifications.appNameList
                        }
                        delegate: NotificationHistoryColumn {
                            required property var modelData
                            appName: modelData
                            width: 380
                            height: ListView.view.height
                        }

                        WheelHandler {
                            onWheel: (event) => root.scrollColumns(root.wheelDelta(event))
                        }
                    }

                    StyledText { // Empty state
                        anchors.centerIn: parent
                        visible: Notifications.list.length === 0
                        text: Translation.tr("No notifications")
                        font.pixelSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colSubtext
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "notificationHistory"

        function toggle(): void {
            GlobalStates.notificationHistoryOpen = !GlobalStates.notificationHistoryOpen;
        }

        function open(): void {
            GlobalStates.notificationHistoryOpen = true;
        }

        function close(): void {
            root.hide();
        }
    }

    GlobalShortcut {
        name: "notificationHistoryToggle"
        description: "Toggles notification history on press"

        onPressed: {
            GlobalStates.notificationHistoryOpen = !GlobalStates.notificationHistoryOpen;
        }
    }
}
