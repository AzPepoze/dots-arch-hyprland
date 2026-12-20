import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property real padding: 16
    property real topPadding: 12
    property real spacing: 10
    property real scrollPadding: 12
    property bool scrolls: true
    property string title: ""
    property string icon: ""
    property string headerTrailing: ""
    readonly property real headerHeight: 28
    default property alias content: body.data
    property alias backdrop: backdropSlot.data

    color: Appearance.m3colors.m3surfaceContainer
    radius: Appearance.rounding.normal
    clip: true
    implicitHeight: column.implicitHeight + root.topPadding + root.padding

    Item {
        id: backdropSlot
        anchors.fill: parent
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.bottomMargin: root.padding
        anchors.topMargin: root.topPadding
        spacing: root.spacing

        RowLayout {
            visible: root.title !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: root.headerHeight
            spacing: 8

            MaterialSymbol {
                visible: root.icon !== ""
                text: root.icon
                iconSize: 20
                color: Appearance.colors.colSubtext
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: root.title
            }
            StyledText {
                visible: root.headerTrailing !== ""
                font.pixelSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colOnLayer1
                text: root.headerTrailing
            }
        }

        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: body.implicitHeight + bottomMargin
            contentWidth: width
            contentHeight: body.height
            interactive: root.scrolls
            bottomMargin: root.scrolls ? root.scrollPadding : 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: body
                width: scroller.width
                height: root.scrolls ? Math.max(implicitHeight, scroller.height) : scroller.height
                spacing: root.spacing
            }
        }
    }
}
