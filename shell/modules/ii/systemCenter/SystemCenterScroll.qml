import QtQuick
import QtQuick.Layouts

Flickable {
    id: root

    property real scrollPadding: 12
    default property alias content: body.data

    contentWidth: width
    contentHeight: body.height
    topMargin: root.scrollPadding
    bottomMargin: root.scrollPadding
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: body
        width: root.width
        height: Math.max(implicitHeight, root.height - root.topMargin - root.bottomMargin)
        spacing: 10
    }
}
