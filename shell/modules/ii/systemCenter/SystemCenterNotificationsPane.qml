import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    spacing: 8

    RowLayout {
        Layout.fillWidth: true

        Item { Layout.fillWidth: true }
        RippleButton {
            buttonText: Translation.tr("Clear all")
            enabled: Notifications.list.length > 0
            onClicked: Notifications.discardAllNotifications()
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        SystemCenterNotifications {
            anchors.fill: parent
            visible: Notifications.list.length > 0
        }
        PagePlaceholder {
            icon: "notifications"
            title: Translation.tr("No notifications")
            shown: Notifications.list.length === 0
        }
    }
}
