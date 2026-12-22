import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.aiPanel
import qs.modules.ii.sidebarLeft.aiChat
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: root

    readonly property AiPanelConstants constants: AiPanelConstants {}
    readonly property int cardPadding: 12

    property bool loaded: false

    Component.onCompleted: root.loaded = GlobalStates.aiBarOpen

    Timer {
        id: unloadTimer
        interval: Appearance.animation.elementMoveExit.duration
        onTriggered: root.loaded = false
    }

    Connections {
        target: GlobalStates
        function onAiBarOpenChanged() {
            if (GlobalStates.aiBarOpen) {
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

            property bool opened: false
            property real slide: GlobalStates.aiBarOpen && panelWindow.opened ? 0 : 1

            Behavior on slide {
                NumberAnimation {
                    duration: GlobalStates.aiBarOpen
                        ? Appearance.animation.elementMoveEnter.duration
                        : Appearance.animation.elementMoveExit.duration
                    easing.type: GlobalStates.aiBarOpen
                        ? Appearance.animation.elementMoveEnter.type
                        : Appearance.animation.elementMoveExit.type
                    easing.bezierCurve: GlobalStates.aiBarOpen
                        ? Appearance.animation.elementMoveEnter.bezierCurve
                        : Appearance.animation.elementMoveExit.bezierCurve
                }
            }

            readonly property real screenHeight: panelWindow.screen?.height ?? 0
            readonly property real maxCardHeight: panelWindow.screenHeight * root.constants.barMaxHeightFraction

            anchors {
                bottom: true
            }
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: root.constants.barWidth + 2 * Appearance.sizes.elevationMargin
            implicitHeight: panelWindow.maxCardHeight + root.constants.barBottomMargin + Appearance.sizes.elevationMargin
            WlrLayershell.namespace: "quickshell:aiBar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            color: "transparent"

            mask: Region {
                item: card
            }

            Component.onCompleted: Qt.callLater(function () {
                panelWindow.opened = true;
                GlobalFocusGrab.addDismissable(panelWindow);
            })
            Component.onDestruction: GlobalFocusGrab.removeDismissable(panelWindow)

            Connections {
                target: GlobalFocusGrab
                function onDismissed() {
                    GlobalStates.aiBarOpen = false;
                }
            }

            StyledRectangularShadow {
                target: card
            }

            Rectangle {
                id: card

                anchors.horizontalCenter: parent.horizontalCenter
                width: root.constants.barWidth
                height: Math.min(chat.preferredHeight + 2 * root.cardPadding, panelWindow.maxCardHeight)
                y: panelWindow.height - root.constants.barBottomMargin - height
                    + panelWindow.slide * (height + root.constants.barBottomMargin)

                Behavior on height {
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                radius: Appearance.rounding.large
                color: Appearance.colors.colLayer0Base
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                clip: true

                FocusScope {
                    id: content
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: GlobalStates.aiBarOpen = false

                    Component.onCompleted: Qt.callLater(function () {
                        chat.focusInput();
                    })

                    AiChatView {
                        id: chat
                        anchors.fill: parent
                        anchors.margins: root.cardPadding
                        compact: true
                        heightLimit: panelWindow.maxCardHeight - 2 * root.cardPadding
                        showSessionButton: false
                    }
                }
            }
        }
    }
}
