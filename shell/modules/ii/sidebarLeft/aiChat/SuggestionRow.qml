import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property var item
    property int rowIndex
    property bool highlighted
    signal hovered(int idx)
    signal picked(var item)

    height: ListView.view.rowHeight
    width: ListView.view.width
    radius: Appearance.rounding.small
    color: highlighted ? Appearance.colors.colSecondaryContainer : "transparent"

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 12
            rightMargin: 12
        }
        spacing: 8

        StyledText {
            text: root.item.displayName ?? root.item.name
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.highlighted ? Appearance.colors.colOnSecondaryContainer : Appearance.m3colors.m3onSurface
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hovered(root.rowIndex)
        onClicked: root.picked(root.item)
    }
}
