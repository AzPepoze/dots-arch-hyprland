pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

Rectangle { // One app column
    id: root
    required property string appName
    readonly property var group: Notifications.groupsByAppName[appName]
    readonly property var notifications: group ? group.notifications.slice().reverse() : []

    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        RowLayout { // Header
            Layout.fillWidth: true
            spacing: 8

            NotificationAppIcon {
                implicitSize: 28
                appIcon: root.group?.appIcon ?? ""
            }
            StyledText {
                Layout.fillWidth: true
                text: root.appName
                font.pixelSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colOnLayer1
                elide: Text.ElideRight
            }
            StyledText {
                text: root.notifications.length
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
            }
        }

        StyledListView { // Notifications, newest first
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6
            clip: true
            model: ScriptModel {
                values: root.notifications
            }
            delegate: NotificationItem {
                required property int index
                required property var modelData
                width: ListView.view.width
                notificationObject: modelData
                expanded: true
            }
        }
    }
}
