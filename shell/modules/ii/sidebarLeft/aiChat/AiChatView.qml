import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "AiTurns.js" as AiTurns

Item {
    id: root
    property bool compact: false
    property bool showSessionButton: true
    property bool showFullscreenButton: true
    property real maxContentWidth: 0
    property real heightLimit: root.height
    property bool expanded: false
    property bool sessionListOpen: false
    readonly property int edgeGap: 6
    readonly property int edgeMargin: root.compact ? 0 : 6
    readonly property real contentWidth: root.maxContentWidth > 0 ? Math.min(root.width, root.maxContentWidth) : root.width
    readonly property real innerWidth: Math.max(0, root.contentWidth - 2 * root.edgeMargin)
    readonly property bool bodyShown: !root.compact || root.expanded
    readonly property bool shownOnScreen: root.visible && (root.QsWindow.window?.visible ?? false)
    readonly property string sessionTitle: Ai.currentSession?.title || Translation.tr("New chat")
    readonly property var unmatchedPermissions: root.findUnmatchedPermissions()
    readonly property bool showStarters: !root.compact && Ai.messages.length === 0 && Ai.serverReady
    readonly property int minExpandedListHeight: 160
    readonly property int heightOutsidePanel: 220
    readonly property int minPanelHeight: 100
    readonly property int maxPanelHeight: 240
    readonly property var starterPrompts: [
        Translation.tr("What's on my calendar today?"),
        Translation.tr("Which task should I do next?"),
        Translation.tr("Summarize what I have open right now")
    ]
    readonly property real preferredHeight: root.compact ? root.compactHeight() : root.implicitHeight

    implicitHeight: column.implicitHeight + 2 * root.edgeMargin

    Component.onCompleted: {
        root.expanded = Ai.busy;
        Qt.callLater(root.takePromptIfVisible);
    }
    onShownOnScreenChanged: root.takePromptIfVisible()

    Connections {
        target: Ai
        function onPromptRequested(text) {
            root.takePromptIfVisible();
        }
    }

    function focusInput() {
        composer.focusInput();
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
        if (!root.shownOnScreen || Ai.pendingPrompt.length === 0) return;
        composer.setText(Ai.takePendingPrompt());
        composer.focusInput();
    }

    function prepareSend() {
        if (root.compact && !root.expanded) {
            Ai.startNewChat();
            root.expanded = true;
        }
    }

    function stackHeight(heights) {
        const total = heights.reduce((sum, height) => sum + height, 0);
        return total + column.spacing * Math.max(0, heights.length - 1);
    }

    function expandedListHeights() {
        return [Math.max(root.minExpandedListHeight, messageListView.contentHeight)];
    }

    function compactHeight() {
        const heights = root.expanded ? root.expandedListHeights() : [];
        if (statusSlot.visible) heights.push(statusSlot.implicitHeight);
        if (pendingArea.visible) heights.push(pendingArea.implicitHeight);
        heights.push(composer.implicitHeight);
        return root.stackHeight(heights);
    }

    ColumnLayout {
        id: column
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: root.edgeMargin
        anchors.bottomMargin: root.edgeMargin
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.innerWidth
        spacing: 6

        RowLayout { // Header: chats, title, new chat, fullscreen
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: 6
            visible: !root.compact && !root.sessionListOpen

            AiMessageControlButton {
                visible: root.showSessionButton
                buttonIcon: "menu"
                onClicked: root.sessionListOpen = true
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignLeft
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.sessionTitle
            }

            AiMessageControlButton {
                buttonIcon: "add"
                onClicked: Ai.startNewChat()
            }

            AiMessageControlButton {
                visible: root.showFullscreenButton
                buttonIcon: "open_in_full"
                onClicked: GlobalStates.openAiFullscreen()
            }
        }

        Item { // Message list: newest first, laid out bottom to top so the newest message stays at the bottom
            id: listArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.sessionListOpen && root.bodyShown
            clip: true

            StyledListView {
                id: messageListView
                anchors.fill: parent
                spacing: 12
                popin: false
                animateAppearance: false
                verticalLayoutDirection: ListView.BottomToTop

                property real distanceFromNewest: 0
                property real settledHeight: 0
                readonly property bool atNewest: distanceFromNewest < 1

                // Qt keeps the scroll position when the list is resized, which would hide the newest message.
                function measureDistance() {
                    if (height === settledHeight) distanceFromNewest = Math.max(0, originY + contentHeight - height - contentY);
                }

                function restoreDistance() {
                    settledHeight = height;
                    contentY = originY + contentHeight - height - distanceFromNewest;
                }

                // Holds the text you scrolled up to while the newest message grows below it.
                function holdPosition(growth) {
                    if (!atNewest) contentY -= growth;
                }

                onContentYChanged: measureDistance()
                onHeightChanged: Qt.callLater(restoreDistance)
                model: ScriptModel {
                    objectProp: "id"
                    values: AiTurns.buildTurns(Ai.messages).reverse()
                }

                delegate: AiMessage {
                    id: messageItem
                    required property var modelData
                    required property int index
                    property real lastHeight: height
                    width: messageListView.width
                    onHeightChanged: {
                        if (messageItem.index === 0) messageListView.holdPosition(messageItem.height - messageItem.lastHeight);
                        messageItem.lastHeight = messageItem.height;
                    }
                    turn: modelData
                    isLast: index === 0
                    busy: Ai.busy
                    awaitingReply: modelData.id === Ai.awaitingUserMessageId
                    permissions: Ai.permissions
                }
            }

            Item {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: root.showStarters ? starters.top : parent.bottom

                PagePlaceholder {
                    anchors.centerIn: parent
                    shown: !root.compact && Ai.messages.length === 0
                    icon: "neurology"
                    title: Ai.serverReady ? Translation.tr("Ask OpenCode") : Translation.tr("Starting OpenCode")
                    description: Ai.serverError.length > 0 ? Ai.serverError : ""
                }
            }

            ColumnLayout {
                id: starters
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 6
                visible: root.showStarters

                Repeater {
                    model: root.starterPrompts

                    delegate: RippleButton {
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: 36
                        colBackground: Appearance.colors.colLayer2
                        onClicked: Ai.sendUserMessage(modelData)

                        contentItem: RowLayout {
                            StyledText {
                                Layout.fillWidth: true
                                Layout.leftMargin: 12
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignLeft
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer2
                                text: modelData
                            }
                        }
                    }
                }
            }

            RippleButton { // Jump back to the newest message
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                implicitWidth: 32
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colLayer2
                visible: !messageListView.atNewest
                onClicked: messageListView.positionViewAtBeginning()

                contentItem: MaterialSymbol {
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    color: Appearance.colors.colOnLayer2
                    text: "arrow_downward"
                }
            }
        }

        ColumnLayout { // Pending permissions and errors, outside the message list
            id: pendingArea
            Layout.fillWidth: true
            Layout.fillHeight: false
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

        Item { // Status line: speed and context, or a notice
            id: statusSlot
            Layout.fillWidth: true
            visible: !root.sessionListOpen && (root.bodyShown || composer.noticeText.length > 0)
            implicitHeight: statusLine.visible ? statusLine.height : 0

            AiStatusLine {
                id: statusLine
                width: statusSlot.width
                noticeText: composer.noticeText
            }
        }

        AiComposer {
            id: composer
            Layout.fillWidth: true
            visible: !root.sessionListOpen
            compact: root.compact
            showSessionButton: root.showSessionButton
            chatShown: root.bodyShown
            maxPanelHeight: Math.max(root.minPanelHeight, Math.min(root.maxPanelHeight, root.heightLimit - root.heightOutsidePanel))
            onSessionsRequested: root.sessionListOpen = true
            onNewChatRequested: {
                Ai.startNewChat();
                root.expanded = false;
            }
            onFullscreenRequested: GlobalStates.openAiFullscreen()
            onAboutToSend: root.prepareSend()
        }
    }

    AiSessionList {
        id: sessionList
        width: root.width
        height: root.height
        edgeGap: root.edgeGap
        property real shownFraction: root.sessionListOpen ? 1 : 0
        x: -root.width * (1 - shownFraction)
        visible: shownFraction > 0
        onCloseRequested: root.sessionListOpen = false

        Behavior on shownFraction {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }
    }
}
