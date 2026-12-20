import qs.modules.common.widgets
import qs.services
import QtQuick
import Quickshell

StyledListView {
    id: root

    spacing: 3

    model: ScriptModel {
        values: Notifications.appNameList
    }
    delegate: NotificationGroup {
        required property int index
        required property var modelData
        width: ListView.view.width
        notificationGroup: Notifications.groupsByAppName[modelData]
    }
}
