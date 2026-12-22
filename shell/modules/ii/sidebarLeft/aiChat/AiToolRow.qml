import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import "AiTurns.js" as AiTurns

ColumnLayout {
    id: root
    required property var part
    property bool startExpanded: false
    property bool expanded: root.startExpanded
    readonly property string title: AiTurns.toolNames(root.part).join(", ")
    readonly property bool finished: root.part.status === "completed" || root.part.status === "error"
    readonly property string statusIcon: root.part.status === "error" ? "error" : "check"

    Layout.fillWidth: true
    spacing: 4

    RippleButton {
        Layout.fillWidth: true
        implicitHeight: 24
        colBackground: "transparent"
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
                color: Appearance.colors.colSubtext
                text: root.title
            }

            MaterialSymbol {
                visible: root.finished
                iconSize: Appearance.font.pixelSize.small
                color: root.part.status === "error" ? Appearance.m3colors.m3error : Appearance.colors.colSubtext
                text: root.statusIcon
            }

            AiSpinner {
                visible: !root.finished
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
}
