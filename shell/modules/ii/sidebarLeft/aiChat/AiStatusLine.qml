import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import "AiFormat.js" as AiFormat

Item {
    id: root
    property string noticeText: ""
    readonly property string statsSeparator: " · "
    readonly property string shownText: root.noticeText.length > 0 ? root.noticeText : root.statsText()

    height: 18
    visible: root.shownText.length > 0

    function statsText() {
        const parts = [root.speedText(), root.contextText()].filter(part => part.length > 0);
        return parts.join(root.statsSeparator);
    }

    function speedText() {
        if (Ai.tokensPerSecond <= 0) return "";
        return Translation.tr("%1 tok/s").arg(Math.round(Ai.tokensPerSecond));
    }

    function contextText() {
        if (Ai.contextUsed <= 0) return "";
        const used = AiFormat.formatTokens(Ai.contextUsed);
        if (Ai.contextLimit <= 0) return used;
        const limit = AiFormat.formatTokens(Ai.contextLimit);
        const percent = Math.round(Ai.contextUsed / Ai.contextLimit * 100);
        return `${used} / ${limit} (${percent}%)`;
    }

    StyledText {
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smallest
        color: Appearance.colors.colSubtext
        text: root.shownText
    }
}
