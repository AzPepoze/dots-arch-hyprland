pragma ComponentBehavior: Bound

import "blocks.js" as Blocks
import qs.modules.common
import QtQuick

// One block's inline markdown (bold, italic, code, links, strikethrough). Text is used instead of TextEdit
// because TextEdit cannot set a line height; selection is therefore not available here.
Text {
    id: root
    required property string markdown
    required property real lineRatio

    text: Blocks.inlineMarkdown(root.markdown)
    textFormat: Text.MarkdownText
    wrapMode: Text.Wrap
    lineHeightMode: Text.FixedHeight
    lineHeight: root.font.pixelSize * root.lineRatio
    linkColor: Appearance.colors.colPrimary
    color: Appearance.colors.colOnLayer1
    font.family: Appearance.font.family.main

    onLinkActivated: link => {
        if (Blocks.isSafeLink(link)) Qt.openUrlExternally(link);
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: root.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
