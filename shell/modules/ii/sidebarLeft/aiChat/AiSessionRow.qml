import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var session
    readonly property bool isCurrent: root.session.id === Ai.currentSessionId
    readonly property string shownTitle: root.session.title.length > 0 ? root.session.title : Translation.tr("New chat")
    property bool renaming: false
    property bool confirmingDelete: false
    readonly property bool showActions: (rowHover.hovered && !root.renaming) || root.confirmingDelete

    Layout.fillWidth: true
    implicitHeight: 40
    radius: Appearance.rounding.small
    color: root.isCurrent ? Appearance.colors.colSecondaryContainer : "transparent"

    function formatAge(updatedMs) {
        const minutes = Math.max(0, Math.floor((Date.now() - updatedMs) / 60000));
        if (minutes < 60) return `${minutes}m`;
        const hours = Math.floor(minutes / 60);
        if (hours < 24) return `${hours}h`;
        return `${Math.floor(hours / 24)}d`;
    }

    function startRename() {
        root.renaming = true;
        renameField.text = root.session.title;
        renameField.forceActiveFocus();
    }

    function finishRename() {
        root.renaming = false;
        const title = renameField.text.trim();
        if (title.length > 0 && title !== root.session.title) Ai.renameSession(root.session.id, title);
    }

    function deleteOrConfirm() {
        if (!root.confirmingDelete) {
            root.confirmingDelete = true;
            confirmTimer.restart();
            return;
        }
        Ai.deleteSession(root.session.id);
    }

    Timer {
        id: confirmTimer
        interval: 3000
        onTriggered: root.confirmingDelete = false
    }

    HoverHandler {
        id: rowHover
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.renaming
        onClicked: {
            Ai.selectSession(root.session.id);
            root.closeRequested();
        }
    }

    signal closeRequested()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 4
        spacing: 6

        Rectangle {
            Layout.preferredWidth: 6
            Layout.preferredHeight: 6
            radius: 3
            visible: root.isCurrent
            color: Appearance.colors.colPrimary
        }

        StyledText {
            id: titleText
            visible: !root.renaming
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: root.shownTitle
        }

        StyledTextInput {
            id: renameField
            visible: root.renaming
            Layout.fillWidth: true
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            onAccepted: root.finishRename()
            Keys.onEscapePressed: root.renaming = false
        }

        StyledText {
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colSubtext
            text: root.formatAge(root.session.updated)
        }

        AiMessageControlButton {
            visible: root.showActions
            buttonIcon: "edit"
            onClicked: root.startRename()
        }

        AiMessageControlButton {
            visible: root.showActions
            buttonIcon: root.confirmingDelete ? "delete_forever" : "delete"
            onClicked: root.deleteOrConfirm()
        }
    }
}
