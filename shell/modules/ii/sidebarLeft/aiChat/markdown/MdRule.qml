import "constants.js" as Constants
import qs.modules.common
import QtQuick

Item {
    id: root
    readonly property var rule: Constants.Style.rule

    width: parent.width
    implicitHeight: root.rule.gap * 2 + root.rule.lineWidth

    Rectangle {
        y: root.rule.gap
        width: root.width
        height: root.rule.lineWidth
        color: Appearance.colors.colOutlineVariant
    }
}
