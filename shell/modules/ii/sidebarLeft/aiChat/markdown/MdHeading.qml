pragma ComponentBehavior: Bound

import "constants.js" as Constants
import QtQuick

Item {
    id: root
    required property var block
    required property bool first

    readonly property var heading: Constants.Style.heading
    readonly property int levelIndex: Math.min(root.block.level - 1, root.heading.maxLevelIndex)
    readonly property real topGap: root.first ? 0 : root.heading.topGap[root.levelIndex]

    width: parent.width
    implicitHeight: label.implicitHeight + root.topGap + root.heading.bottomGap

    MdInline {
        id: label
        y: root.topGap
        width: root.width
        markdown: root.block.text
        font.pixelSize: root.heading.pixelSize[root.levelIndex]
        font.weight: Font.DemiBold
        lineRatio: root.heading.lineHeight
    }
}
