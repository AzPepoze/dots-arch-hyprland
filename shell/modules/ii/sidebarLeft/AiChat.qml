import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarLeft.aiChat
import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    property bool sessionListOpen: false
    readonly property int edgeGap: 6
    readonly property string sessionTitle: Ai.currentSession?.title || Translation.tr("New chat")
    readonly property var unmatchedPermissions: root.findUnmatchedPermissions()

    Component.onCompleted: root.takePromptIfVisible()
    onVisibleChanged: root.takePromptIfVisible()
    onSessionListOpenChanged: {
        if (root.sessionListOpen) modelPicker.closePopup();
    }

    function collectCallIds() {
        const callIds = [];
        for (const message of Array.from(Ai.messages)) {
            for (const part of Array.from(message.parts)) callIds.push(part.id);
        }
        return callIds;
    }

    function findUnmatchedPermissions() {
        const callIds = root.collectCallIds();
        return Ai.permissions.filter(request => !callIds.includes(request.metadata?.callID));
    }

    function describePermission(request) {
        return [request.action, ...request.resources].join(" ");
    }

    function takePromptIfVisible() {
        if (!root.visible || Ai.pendingPrompt.length === 0) return;
        messageInputField.text = Ai.takePendingPrompt();
        messageInputField.forceActiveFocus();
    }

    function sendInput() {
        Ai.sendUserMessage(messageInputField.text);
        messageInputField.text = "";
    }

    Connections {
        target: Ai
        function onPromptRequested(text) {
            root.takePromptIfVisible();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.edgeGap
        spacing: 6

        RowLayout { // Header: model picker, title, chats, new chat
            Layout.fillWidth: true
            spacing: 6
            visible: !root.sessionListOpen

            AiModelPicker {
                id: modelPicker
                Layout.maximumWidth: root.width * 0.5
                edgeGap: root.edgeGap
                boundary: root
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.sessionTitle
            }

            AiMessageControlButton {
                buttonIcon: "menu"
                onClicked: root.sessionListOpen = true
            }

            AiMessageControlButton {
                buttonIcon: "add"
                onClicked: Ai.newSession()
            }
        }

        Item { // Message list: newest first, laid out bottom to top so the newest message stays at the bottom
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.sessionListOpen
            clip: true

            StyledListView {
                id: messageListView
                anchors.fill: parent
                spacing: 12
                popin: false
                verticalLayoutDirection: ListView.BottomToTop
                model: ScriptModel {
                    values: [...Ai.messages].reverse()
                }

                delegate: AiMessage {
                    required property var modelData
                    width: messageListView.width
                    messageData: modelData
                    busy: Ai.busy
                    awaitingText: modelData.id === Ai.awaitingUserMessageId
                    permissions: Ai.permissions
                }
            }

            PagePlaceholder {
                anchors.centerIn: parent
                shown: Ai.messages.length === 0
                icon: "neurology"
                title: Ai.serverReady ? Translation.tr("Ask OpenCode") : Translation.tr("Starting OpenCode")
                description: Ai.serverError.length > 0 ? Ai.serverError : ""
            }
        }

        ColumnLayout { // Pending permissions and errors, outside the message list
            id: pendingArea
            Layout.fillWidth: true
            spacing: 6
            visible: root.unmatchedPermissions.length > 0 || Ai.lastError.length > 0

            Repeater {
                model: root.unmatchedPermissions

                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WrapAnywhere
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: root.describePermission(modelData)
                    }

                    AiPermissionButtons {
                        Layout.fillWidth: true
                        onDecided: decision => Ai.replyPermission(modelData.id, decision)
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: Ai.lastError.length > 0
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.m3colors.m3error
                text: Ai.lastError
            }
        }

        RowLayout { // Input: Enter sends, Shift+Enter adds a line
            Layout.fillWidth: true
            spacing: 6
            visible: !root.sessionListOpen

            StyledTextArea {
                id: messageInputField
                Layout.fillWidth: true
                wrapMode: TextEdit.Wrap
                placeholderText: Translation.tr("Message…")
                Keys.onPressed: event => {
                    const isReturn = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    if (!isReturn || (event.modifiers & Qt.ShiftModifier)) return;
                    root.sendInput();
                    event.accepted = true;
                }
            }

            AiMessageControlButton {
                buttonIcon: "send"
                enabled: messageInputField.text.trim().length > 0
                onClicked: root.sendInput()
            }
        }
    }

    AiSessionList {
        id: sessionList
        width: root.width
        height: root.height
        edgeGap: root.edgeGap
        x: root.sessionListOpen ? 0 : -root.width
        visible: x > -root.width
        onCloseRequested: root.sessionListOpen = false

        Behavior on x {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }
    }
}
