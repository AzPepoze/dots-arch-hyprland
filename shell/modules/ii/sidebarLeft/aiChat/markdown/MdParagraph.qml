import "constants.js" as Constants
import qs.modules.common
import QtQuick

Item {
    id: root
    required property var block

    readonly property var body: Constants.Style.body

    width: parent.width
    implicitHeight: label.implicitHeight + root.body.bottomGap

    MdInline {
        id: label
        width: root.width
        markdown: root.block.text
        font.pixelSize: root.body.pixelSize
        lineRatio: root.body.lineHeight
    }
}
