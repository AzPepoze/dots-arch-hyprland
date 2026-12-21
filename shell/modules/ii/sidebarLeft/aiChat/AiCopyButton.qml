import qs.modules.common
import qs.modules.common.widgets
import QtQuick

AiMessageControlButton {
    id: root
    property string copyText: ""
    buttonIcon: activated ? "inventory" : "content_copy"
    onClicked: {
        copyHelper.text = root.copyText;
        copyHelper.selectAll();
        copyHelper.copy();
        root.activated = true;
        resetTimer.restart();
    }

    TextEdit {
        id: copyHelper
        visible: false
    }

    Timer {
        id: resetTimer
        interval: 1200
        onTriggered: root.activated = false
    }
}
