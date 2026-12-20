import qs.services
import qs.modules.common
import qs.modules.ii.systemCenter
import qs.modules.ii.sidebarLeft
import qs.modules.ii.sidebarRight.pomodoro
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property int currentIndex: 1
    readonly property int aiTabIndex: 0

    readonly property var tabs: [
        { icon: "neurology", name: Translation.tr("AI"), badge: 0 },
        { icon: "checklist", name: Translation.tr("Todo"), badge: 0 },
        { icon: "timer", name: Translation.tr("Timer"), badge: 0 },
        { icon: "timer_play", name: Translation.tr("Stopwatch"), badge: 0 },
        { icon: "sticky_note_2", name: Translation.tr("Notes"), badge: 0 },
        { icon: "notifications", name: Translation.tr("Notifications"), badge: Notifications.list.length }
    ]

    spacing: 12

    function focusAiInput() {
        if (root.currentIndex === root.aiTabIndex) aiChat.inputField.forceActiveFocus()
    }

    onCurrentIndexChanged: Qt.callLater(root.focusAiInput)
    Component.onCompleted: Qt.callLater(root.focusAiInput)

    RowLayout {
        Layout.fillWidth: true
        spacing: 18

        Repeater {
            model: root.tabs

            delegate: SystemCenterTab {
                required property var modelData
                required property int index

                icon: modelData.icon
                tooltip: modelData.name
                badgeCount: modelData.badge
                selected: root.currentIndex === index
                onClicked: root.currentIndex = index
            }
        }
    }

    StackLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        currentIndex: root.currentIndex

        AiChat {
            id: aiChat
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        SystemCenterTasks {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        SystemCenterScroll {
            Layout.fillWidth: true
            Layout.fillHeight: true
            PomodoroTimer {
                Layout.fillWidth: true
            }
        }
        SystemCenterScroll {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Stopwatch {
                Layout.fillWidth: true
            }
        }
        SystemCenterNotes {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        SystemCenterNotificationsPane {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
