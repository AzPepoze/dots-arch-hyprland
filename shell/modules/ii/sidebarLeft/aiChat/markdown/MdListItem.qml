import "constants.js" as Constants
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

Item {
    id: root
    required property var block

    readonly property var list: Constants.Style.list
    readonly property var body: Constants.Style.body
    readonly property real textX: root.block.depth * root.list.indentPerLevel + root.list.markerWidth
    readonly property real gapBelow: root.block.nextType === Constants.Style.types.item ? root.list.itemGap : root.list.bottomGap

    width: parent.width
    implicitHeight: label.implicitHeight + root.gapBelow

    Item {
        x: root.block.depth * root.list.indentPerLevel
        width: root.list.markerWidth
        height: label.implicitHeight

        MdInline {
            visible: root.block.checked === null
            width: parent.width
            markdown: root.block.marker
            color: Appearance.colors.colSubtext
            font.pixelSize: root.body.pixelSize
            lineRatio: root.body.lineHeight
        }

        MaterialSymbol {
            visible: root.block.checked !== null
            anchors.top: parent.top
            text: root.block.checked ? "check_box" : "check_box_outline_blank"
            iconSize: root.body.pixelSize
            color: Appearance.colors.colSubtext
        }
    }

    MdInline {
        id: label
        x: root.textX
        width: root.width - root.textX
        markdown: root.block.text
        font.pixelSize: root.body.pixelSize
        lineRatio: root.body.lineHeight
    }
}
