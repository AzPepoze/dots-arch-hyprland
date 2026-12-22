import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Contract stub: the chat page slice replaces this file.
Item {
    id: root
    property bool compact: false
    property bool showSessionButton: true
    property bool showFullscreenButton: true
    property real maxContentWidth: 0
    readonly property real preferredHeight: 104

    function focusInput() {
        input.forceActiveFocus();
    }

    StyledTextArea {
        id: input
        anchors.fill: parent
        placeholderText: "stub chat view"
    }
}
