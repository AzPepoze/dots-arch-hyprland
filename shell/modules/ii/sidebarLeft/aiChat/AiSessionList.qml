import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property int edgeGap
    property bool showBackButton: true
    signal closeRequested()

    color: Appearance.colors.colLayer1Base
    radius: Appearance.rounding.normal

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.edgeGap
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.maximumHeight: implicitHeight
            spacing: 6

            AiMessageControlButton {
                Layout.fillWidth: false
                buttonIcon: "arrow_back"
                visible: root.showBackButton
                onClicked: root.closeRequested()
            }

            StyledText {
                Layout.fillWidth: true
                font.pixelSize: Appearance.font.pixelSize.normal
                color: Appearance.colors.colOnLayer1
                text: Translation.tr("Chats")
            }

            RippleButton {
                implicitHeight: 28
                buttonText: Translation.tr("+ New")
                colBackground: Appearance.colors.colLayer2
                onClicked: {
                    Ai.startNewChat();
                    root.closeRequested();
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledListView {
                anchors.fill: parent
                spacing: 2
                popin: false
                model: Ai.sessions

                delegate: AiSessionRow {
                    required property var modelData
                    session: modelData
                    width: ListView.view.width
                    onCloseRequested: root.closeRequested()
                }
            }

            StyledText {
                anchors.centerIn: parent
                visible: Ai.sessions.length === 0
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: Translation.tr("No chats yet")
            }
        }
    }
}
