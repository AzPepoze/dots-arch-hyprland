import qs
import qs.modules.common
import qs.services
import qs.modules.ii.appGrid
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    property bool loaded: false

    Component.onCompleted: root.loaded = GlobalStates.appGridOpen

    function toggle() {
        GlobalStates.appGridOpen = !GlobalStates.appGridOpen;
    }

    function close() {
        GlobalStates.appGridOpen = false;
    }

    Timer {
        id: unloadTimer
        interval: Appearance.animation.elementMoveExit.duration
        onTriggered: root.loaded = false
    }

    Connections {
        target: GlobalStates
        function onAppGridOpenChanged() {
            if (GlobalStates.appGridOpen) {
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
            WlrLayershell.namespace: "quickshell:appGrid"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            FocusScope {
                id: content
                anchors.fill: parent
                focus: true

                property bool entered: false

                opacity: GlobalStates.appGridOpen && content.entered ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: GlobalStates.appGridOpen
                            ? Appearance.animation.elementMoveEnter.duration
                            : Appearance.animation.elementMoveExit.duration
                        easing.type: GlobalStates.appGridOpen
                            ? Appearance.animation.elementMoveEnter.type
                            : Appearance.animation.elementMoveExit.type
                        easing.bezierCurve: GlobalStates.appGridOpen
                            ? Appearance.animation.elementMoveEnter.bezierCurve
                            : Appearance.animation.elementMoveExit.bezierCurve
                    }
                }

                Component.onCompleted: Qt.callLater(function () {
                    content.entered = true;
                })

                Rectangle {
                    anchors.fill: parent
                    color: Appearance.colors.colScrim

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.close()
                    }
                }

                AppGridContent {
                    anchors.fill: parent
                    onCloseRequested: root.close()
                }
            }
        }
    }

    IpcHandler {
        target: "appGrid"

        function toggle(): void {
            root.toggle();
        }

        function close(): void {
            root.close();
        }
    }

    CompositorGlobalShortcut {
        name: "appGridToggle"
        description: "Toggles the app grid on press"

        onPressed: {
            GlobalStates.superReleaseMightTrigger = false;
            root.toggle();
        }
    }
}
