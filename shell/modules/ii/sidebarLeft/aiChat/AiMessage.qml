import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import QtQuick
import QtQuick.Layouts
import "AiTurns.js" as AiTurns

Item {
    id: root
    required property var turn
    property bool busy: false
    property bool isLast: false
    property bool awaitingReply: false
    property var permissions: []

    readonly property var messageData: root.turn.messages[0]
    readonly property var parts: AiTurns.turnParts(root.turn.messages)
    readonly property var segments: AiTurns.buildSegments(root.parts)
    readonly property string errorMessage: root.firstError()
    readonly property bool isUser: root.messageData.role === "user"
    readonly property bool isAssistant: root.messageData.role === "assistant"
    readonly property bool isNotice: root.messageData.role === "notice"
    readonly property real bubbleMaxWidthRatio: 0.8
    readonly property int bubbleHorizontalPadding: 24
    readonly property int bubbleVerticalPadding: 16
    readonly property int bodyPixelSize: 15
    readonly property real bodyLineHeight: 22.5
    readonly property string plainText: root.parts
        .filter(part => part.type === "text")
        .map(part => part.text)
        .join("\n\n")
    property bool editing: false

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight

    HoverHandler {
        id: hover
    }

    function firstError() {
        const errors = root.turn.messages.map(message => message.error);
        return errors.find(error => error.length > 0) ?? "";
    }

    function startEditing() {
        root.editing = true;
        editor.text = root.messageData.text;
        editor.forceActiveFocus();
    }

    function saveEdit() {
        root.editing = false;
        Ai.editMessage(root.messageData.id, editor.text);
    }

    function cancelEdit() {
        root.editing = false;
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 4

        StyledText {
            id: noticeText
            visible: root.isNotice
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: root.messageData.text
        }

        StyledText {
            id: attachedLabel
            visible: root.isUser && root.messageData.attachmentCount > 0
            Layout.alignment: Qt.AlignRight
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colSubtext
            text: Translation.tr("%1 attached").arg(root.messageData.attachmentCount)
        }

        Rectangle {
            id: bubble
            visible: root.isUser
            Layout.alignment: Qt.AlignRight
            Layout.maximumWidth: root.width * root.bubbleMaxWidthRatio
            implicitWidth: bubbleText.implicitWidth + root.bubbleHorizontalPadding
            implicitHeight: bubbleText.implicitHeight + root.bubbleVerticalPadding
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2

            StyledText {
                id: bubbleText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, bubble.parent.width * root.bubbleMaxWidthRatio - root.bubbleHorizontalPadding)
                wrapMode: Text.Wrap
                font.pixelSize: root.bodyPixelSize
                lineHeight: root.bodyLineHeight
                lineHeightMode: Text.FixedHeight
                color: Appearance.colors.colOnLayer2
                text: root.messageData.text
            }
        }

        AiWaitingRow {
            visible: root.awaitingReply
            Layout.fillWidth: true
            Layout.topMargin: 8
            startedAt: root.messageData.created
        }

        StyledTextArea {
            id: editor
            visible: root.isUser && root.editing
            Layout.fillWidth: true
            wrapMode: TextEdit.Wrap
            font.pixelSize: root.bodyPixelSize
            color: Appearance.colors.colOnLayer2
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.cancelEdit();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return && !(event.modifiers & Qt.ShiftModifier)) {
                    root.saveEdit();
                    event.accepted = true;
                }
            }
        }

        ColumnLayout {
            visible: root.isAssistant
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: ScriptModel {
                    objectProp: "key"
                    values: root.segments
                }

                delegate: Item {
                    id: segmentItem
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: segmentLoader.item?.implicitHeight ?? 0

                    function isLiveSegment() {
                        return root.busy && root.isLast && segmentItem.index === root.segments.length - 1;
                    }

                    Loader {
                        id: segmentLoader
                        width: segmentItem.width
                        sourceComponent: segmentItem.modelData.type === "text" ? textComponent : activityComponent
                    }

                    Component {
                        id: textComponent
                        AiTextPart {
                            text: segmentItem.modelData.parts[0].text
                            streaming: segmentItem.modelData.parts[0].streaming
                        }
                    }

                    Component {
                        id: activityComponent
                        AiActivityGroup {
                            parts: segmentItem.modelData.parts
                            live: segmentItem.isLiveSegment()
                            permissions: root.permissions
                        }
                    }
                }
            }
        }

        StyledText {
            id: errorText
            visible: root.isAssistant && root.errorMessage.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.errorMessage === Translation.tr("Stopped") ? Appearance.colors.colSubtext : Appearance.m3colors.m3error
            text: root.errorMessage
        }

        RowLayout {
            id: actions
            Layout.fillWidth: false
            Layout.alignment: root.isUser ? Qt.AlignRight : Qt.AlignLeft
            spacing: 2
            opacity: hover.hovered || root.editing ? 1 : 0
            visible: !root.editing && !root.isNotice

            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }

            AiMessageControlButton {
                visible: root.isUser
                enabled: !root.busy
                buttonIcon: "edit"
                onClicked: root.startEditing()
            }

            AiMessageControlButton {
                visible: !root.isUser
                enabled: !root.busy
                buttonIcon: "refresh"
                onClicked: Ai.regenerate(root.messageData.id)
            }

            AiCopyButton {
                visible: !root.isUser
                copyText: root.plainText
            }
        }
    }
}
