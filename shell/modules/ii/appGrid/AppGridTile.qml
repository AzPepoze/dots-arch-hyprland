import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.appGrid
import QtQuick

Item {
    id: root

    required property var entry
    property bool selected: false

    readonly property AppGridConstants constants: AppGridConstants {}
    readonly property string iconName: root.entry?.icon ?? ""
    readonly property real iconSpace: background.height - root.constants.tilePadding * 2 - root.constants.iconNameGap - nameText.implicitHeight
    readonly property real iconSize: Math.max(0, Math.min(root.constants.iconSize, root.iconSpace))

    signal activated()

    Rectangle {
        id: background
        anchors.fill: parent
        anchors.margins: root.constants.tileMargin
        radius: Appearance.rounding.large
        color: root.selected ? Appearance.colors.colSecondaryContainer
            : mouse.containsMouse ? Appearance.colors.colLayer1Hover
            : "transparent"

        Column {
            anchors.centerIn: parent
            width: parent.width - root.constants.tilePadding * 2
            spacing: root.constants.iconNameGap

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                // Without an explicit size, Kirigami.Icon paints at the icon's raw pixel size
                width: root.iconSize
                height: root.iconSize
                source: SystemAppearance.iconPath(AppSearch.iconExists(root.iconName) ? root.iconName : "application-x-executable")
            }

            StyledText {
                id: nameText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.entry?.name ?? ""
                elide: Text.ElideRight
                maximumLineCount: 1
                color: root.selected ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer0
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
