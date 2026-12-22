import "markdown/constants.js" as Constants
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Code is drawn with Text (TextEdit cannot set the 1.45 line height), so it has no text selection; the copy button copies it.
Item {
    id: root
    required property string code
    property string lang: ""

    readonly property var style: Constants.Style.code
    readonly property real boxPadding: root.style.padding

    width: parent.width
    implicitHeight: box.height + root.style.bottomGap

    Rectangle {
        id: box
        width: root.width
        height: content.height + root.boxPadding * 2
        radius: Appearance.rounding.small
        color: Appearance.colors.colLayer2

        Column {
            id: content
            x: root.boxPadding
            y: root.boxPadding
            width: box.width - root.boxPadding * 2
            height: childrenRect.height
            spacing: 4

            Item {
                width: content.width
                height: root.style.headerHeight

                StyledText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: root.lang
                }

                AiCopyButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    copyText: root.code
                }
            }

            Flickable {
                id: scroller
                width: content.width
                height: codeText.implicitHeight
                clip: true
                contentWidth: codeText.implicitWidth
                contentHeight: codeText.implicitHeight
                flickableDirection: Flickable.HorizontalFlick

                Text {
                    id: codeText
                    text: root.code
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: root.style.pixelSize
                    lineHeight: root.style.pixelSize * root.style.lineHeight
                    lineHeightMode: Text.FixedHeight
                    color: Appearance.colors.colOnLayer2
                }
            }
        }
    }
}
