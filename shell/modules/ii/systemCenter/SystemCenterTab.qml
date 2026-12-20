import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string text: ""
    property string icon: ""
    property string tooltip: ""
    property int badgeCount: 0
    property bool selected: false

    readonly property bool iconMode: root.icon !== ""
    readonly property color tabColor: root.selected ? Appearance.colors.colPrimary : Appearance.colors.colSubtext

    signal clicked()

    implicitWidth: contentRow.implicitWidth
    implicitHeight: contentRow.implicitHeight + 9

    RowLayout {
        id: contentRow
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        MaterialSymbol {
            visible: root.iconMode
            text: root.icon
            iconSize: 22
            color: root.tabColor
        }
        StyledText {
            visible: !root.iconMode
            font.pixelSize: Appearance.font.pixelSize.normal
            color: root.tabColor
            text: root.text
        }
        StyledText {
            visible: root.badgeCount > 0
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.tabColor
            text: `${root.badgeCount}`
        }
    }

    Rectangle {
        anchors.top: contentRow.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        width: contentRow.width
        height: 3
        radius: 2
        color: Appearance.colors.colPrimary
        visible: root.selected
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    StyledToolTip {
        // MouseArea has containsMouse, not hovered, so the tip needs the extra condition.
        text: root.tooltip
        extraVisibleCondition: mouseArea.containsMouse && root.tooltip !== ""
    }
}
