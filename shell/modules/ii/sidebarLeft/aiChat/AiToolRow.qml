import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var part
    property var pendingPermission: null
    property bool expanded: false
    readonly property string statusIcon: {
        if (root.part.status === "completed") return "check";
        if (root.part.status === "error") return "error";
        return "progress_activity";
    }

    Layout.fillWidth: true
    spacing: 4

    RippleButton {
        Layout.fillWidth: true
        implicitHeight: 28
        colBackground: Appearance.colors.colLayer2
        onClicked: root.expanded = !root.expanded

        contentItem: RowLayout {
            spacing: 6

            MaterialSymbol {
                iconSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: root.expanded ? "expand_more" : "chevron_right"
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: Appearance.font.family.monospace
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer2
                text: root.part.name
            }

            MaterialSymbol {
                iconSize: Appearance.font.pixelSize.small
                color: root.part.status === "error" ? Appearance.m3colors.m3error : Appearance.colors.colSubtext
                text: root.statusIcon
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        visible: root.expanded
        spacing: 4

        StyledText {
            Layout.fillWidth: true
            wrapMode: Text.WrapAnywhere
            font.family: Appearance.font.family.monospace
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: JSON.stringify(root.part.input, null, 2)
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.part.error.length > 0
            wrapMode: Text.WrapAnywhere
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.m3colors.m3error
            text: root.part.error
        }
    }

    AiPermissionButtons {
        Layout.fillWidth: true
        visible: root.pendingPermission !== null
        onDecided: decision => Ai.replyPermission(root.pendingPermission.id, decision)
    }
}
