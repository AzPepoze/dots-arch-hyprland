import qs
import qs.modules.common
import qs.modules.ii.aiPanel
import qs.modules.ii.sidebarLeft.aiChat
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

Scope {
    id: root

    readonly property AiPanelConstants constants: AiPanelConstants {}

    property bool loaded: false

    Component.onCompleted: root.loaded = GlobalStates.aiFullscreenOpen

    Timer {
        id: unloadTimer
        interval: Appearance.animation.elementMoveExit.duration
        onTriggered: root.loaded = false
    }

    Connections {
        target: GlobalStates
        function onAiFullscreenOpenChanged() {
            if (GlobalStates.aiFullscreenOpen) {
                unloadTimer.stop();
                root.loaded = true;
            } else {
                unloadTimer.restart();
            }
        }
    }

    Loader {
        active: root.loaded
        sourceComponent: PanelWindow {
            id: panelWindow

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:aiFullscreen"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            FocusScope {
                id: content
                anchors.fill: parent
                focus: true

                property bool entered: false

                Keys.onEscapePressed: GlobalStates.aiFullscreenOpen = false

                opacity: GlobalStates.aiFullscreenOpen && content.entered ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: GlobalStates.aiFullscreenOpen
                            ? Appearance.animation.elementMoveEnter.duration
                            : Appearance.animation.elementMoveExit.duration
                        easing.type: GlobalStates.aiFullscreenOpen
                            ? Appearance.animation.elementMoveEnter.type
                            : Appearance.animation.elementMoveExit.type
                        easing.bezierCurve: GlobalStates.aiFullscreenOpen
                            ? Appearance.animation.elementMoveEnter.bezierCurve
                            : Appearance.animation.elementMoveExit.bezierCurve
                    }
                }

                Component.onCompleted: Qt.callLater(function () {
                    content.entered = true;
                    chat.focusInput();
                })

                Rectangle {
                    anchors.fill: parent
                    color: Appearance.colors.colLayer0Base
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.constants.edgePadding
                    spacing: root.constants.columnGap

                    AiSessionList {
                        Layout.preferredWidth: root.constants.sessionListWidth
                        Layout.maximumWidth: root.constants.sessionListWidth
                        Layout.fillHeight: true
                        edgeGap: 6
                        showBackButton: false
                    }

                    AiChatView {
                        id: chat
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        showSessionButton: false
                        showFullscreenButton: false
                        maxContentWidth: root.constants.contentMaxWidth
                    }
                }

                AiMessageControlButton {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: root.constants.edgePadding
                    buttonIcon: "close_fullscreen"
                    onClicked: GlobalStates.aiFullscreenOpen = false
                }
            }
        }
    }
}
