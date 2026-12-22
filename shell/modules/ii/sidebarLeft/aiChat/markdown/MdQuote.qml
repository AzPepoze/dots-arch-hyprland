import "constants.js" as Constants
import qs.modules.common
import QtQuick

Item {
    id: root
    required property var block

    readonly property var quote: Constants.Style.quote
    readonly property var body: Constants.Style.body
    readonly property real textX: root.quote.barWidth + root.quote.gap

    width: parent.width
    implicitHeight: label.implicitHeight + root.quote.bottomGap

    Rectangle {
        width: root.quote.barWidth
        height: label.implicitHeight
        color: Appearance.colors.colPrimary
    }

    MdInline {
        id: label
        x: root.textX
        width: root.width - root.textX
        markdown: root.block.text
        color: Appearance.colors.colSubtext
        font.pixelSize: root.body.pixelSize
        lineRatio: root.body.lineHeight
    }
}
