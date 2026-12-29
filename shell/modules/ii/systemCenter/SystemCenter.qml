import qs
import qs.modules.common
import qs.services
import qs.modules.ii.systemCenter
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: root

    property bool open: false
    property bool reallyVisible: false
    property bool calendarFullscreen: false

    readonly property SystemCenterConstants constants: SystemCenterConstants {}

    visible: reallyVisible
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:systemCenter"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: reallyVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Reset on open, not on close, so nothing jumps during the fade out.
    function toggle() {
        if (!root.open) root.calendarFullscreen = false;
        root.open = !root.open;
    }

    function toggleCalendar() {
        if (root.open && root.calendarFullscreen) {
            root.open = false;
            return;
        }
        root.calendarFullscreen = true;
        root.open = true;
    }

    onOpenChanged: {
        if (open) {
            closeHoldTimer.stop();
            root.reallyVisible = true;
        } else {
            closeHoldTimer.restart();
        }
    }

    Timer {
        id: closeHoldTimer
        interval: root.constants.exitDuration
        onTriggered: root.reallyVisible = false
    }

    FocusScope {
        id: content
        anchors.fill: parent
        focus: root.reallyVisible

        Keys.onEscapePressed: root.open = false

        Rectangle {
            id: scrim
            anchors.fill: parent
            opacity: root.open ? 1 : 0

            property real drift: 0
            property color accent: Appearance.m3colors.m3primary

            SequentialAnimation on drift {
                running: root.open
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: root.constants.scrimDriftDuration; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: root.constants.scrimDriftDuration; easing.type: Easing.InOutSine }
            }

            SequentialAnimation on accent {
                running: root.open
                loops: Animation.Infinite
                ColorAnimation { to: Appearance.m3colors.m3tertiary; duration: root.constants.scrimHueDuration; easing.type: Easing.InOutSine }
                ColorAnimation { to: Appearance.m3colors.m3secondary; duration: root.constants.scrimHueDuration; easing.type: Easing.InOutSine }
                ColorAnimation { to: Appearance.m3colors.m3primary; duration: root.constants.scrimHueDuration; easing.type: Easing.InOutSine }
            }

            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.rgba(0, 0, 0, root.constants.scrimTopOpacity)
                }
                GradientStop {
                    position: 0.35 + 0.3 * scrim.drift
                    color: Qt.rgba(0, 0, 0, root.constants.dimOpacity)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(scrim.accent.r * 0.35, scrim.accent.g * 0.35, scrim.accent.b * 0.35, root.constants.scrimBottomOpacity)
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: root.constants.exitDuration
                }
            }
        }

        Item {
            id: panel
            anchors.fill: parent
            opacity: root.open ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.constants.exitDuration
                    easing.type: Easing.OutCubic
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.constants.edgePadding
                spacing: root.constants.columnGap

                SystemCenterLeft {
                    visible: !root.calendarFullscreen
                    Layout.preferredWidth: parent.width * root.constants.leftWidthFraction
                    Layout.maximumWidth: parent.width * root.constants.leftWidthFraction
                    Layout.fillHeight: true
                    screen: root.screen
                }

                SystemCenterMiddle {
                    calendarFullscreen: root.calendarFullscreen
                    onCalendarFullscreenToggled: root.calendarFullscreen = !root.calendarFullscreen
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                SystemCenterRight {
                    visible: !root.calendarFullscreen
                    Layout.preferredWidth: parent.width * root.constants.rightWidthFraction
                    Layout.maximumWidth: parent.width * root.constants.rightWidthFraction
                    Layout.fillHeight: true
                }
            }
        }
    }

    Connections {
        target: GlobalStates
        function onAiFullscreenOpenChanged() {
            if (GlobalStates.aiFullscreenOpen) root.open = false;
        }
    }

    IpcHandler {
        target: "systemCenter"

        function toggle(): void {
            root.toggle();
        }

        function toggleCalendar(): void {
            root.toggleCalendar();
        }
    }

    CompositorGlobalShortcut {
        name: "systemCenterToggle"
        description: "Toggles the system center on press"

        onPressed: root.toggle()
    }

    CompositorGlobalShortcut {
        name: "systemCenterCalendarToggle"
        description: "Toggles the full screen calendar on press"

        onPressed: root.toggleCalendar()
    }
}
