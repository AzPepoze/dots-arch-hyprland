import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var part
    property var expandedOverride: null
    property bool startExpanded: false
    readonly property bool streaming: root.part.streaming
    readonly property bool expanded: root.expandedOverride ?? root.startExpanded
    readonly property real thoughtSeconds: (root.part.completed - root.part.created) / 1000
    readonly property string headerText: root.streaming
        ? Translation.tr("Thinking")
        : Translation.tr("Thought for %1s").arg(Math.round(root.thoughtSeconds))

    Layout.fillWidth: true
    spacing: 4

    RippleButton {
        Layout.fillWidth: true
        implicitHeight: 24
        colBackground: "transparent"
        onClicked: root.expandedOverride = !root.expanded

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
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.headerText
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        visible: root.expanded
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        lineHeight: 1.4
        lineHeightMode: Text.ProportionalHeight
        color: Appearance.colors.colSubtext
        text: root.part.text
    }
}
