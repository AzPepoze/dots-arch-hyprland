import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

Item {
    id: root
    property string noticeText: ""
    readonly property string shownText: root.noticeText.length > 0 ? root.noticeText : root.statsText()

    height: 18
    visible: root.shownText.length > 0

    function statsText() {
        return root.speedText();
    }

    function speedText() {
        if (Ai.tokensPerSecond <= 0) return "";
        return Translation.tr("%1 tok/s").arg(Math.round(Ai.tokensPerSecond));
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
