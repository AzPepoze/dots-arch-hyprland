import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var messageData
    property bool busy: false
    property bool awaitingText: false
    property var permissions: []

    readonly property bool isUser: root.messageData.role === "user"
    readonly property bool isAssistant: root.messageData.role === "assistant"
    readonly property bool isNotice: root.messageData.role === "notice"
    readonly property real bubbleMaxWidthRatio: 0.8
    readonly property int bubbleHorizontalPadding: 24
    readonly property int bubbleVerticalPadding: 16
    readonly property int bodyPixelSize: 15
    readonly property real bodyLineHeight: 22.5
    readonly property int waitingPulseDuration: 600
    readonly property string plainText: root.messageData.parts
        .filter(part => part.type === "text")
        .map(part => part.text)
        .join("\n\n")
    property bool editing: false

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight

    HoverHandler {
        id: hover
    }

    function permissionFor(part) {
        return root.permissions.find(request => request.metadata?.callID === part.id) ?? null;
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

        StyledText {
            id: waitingDots
            visible: root.awaitingText
            Layout.alignment: Qt.AlignRight
            font.pixelSize: root.bodyPixelSize
            color: Appearance.colors.colSubtext
            text: "…"

            SequentialAnimation on opacity {
                running: waitingDots.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0.2; to: 1; duration: root.waitingPulseDuration }
                NumberAnimation { from: 1; to: 0.2; duration: root.waitingPulseDuration }
            }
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
                    values: root.messageData.parts
                }

                delegate: Item {
                    id: partItem
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: partLoader.item?.implicitHeight ?? 0

                    function componentFor(part) {
                        if (part.type === "tool") return toolComponent;
                        if (part.type === "reasoning") return reasoningComponent;
                        return textComponent;
                    }

                    Loader {
                        id: partLoader
                        width: partItem.width
                        sourceComponent: partItem.componentFor(partItem.modelData)
                    }

                    Component {
                        id: textComponent
                        AiTextPart {
                            text: partItem.modelData.text
                            streaming: partItem.modelData.streaming
                        }
                    }

                    Component {
                        id: reasoningComponent
                        AiReasoningPart {
                            part: partItem.modelData
                        }
                    }

                    Component {
                        id: toolComponent
                        AiToolRow {
                            part: partItem.modelData
                            pendingPermission: root.permissionFor(partItem.modelData)
                        }
                    }
                }
            }
        }

        StyledText {
            id: errorText
            visible: root.isAssistant && root.messageData.error.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.messageData.error === Translation.tr("Stopped") ? Appearance.colors.colSubtext : Appearance.m3colors.m3error
            text: root.messageData.error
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
