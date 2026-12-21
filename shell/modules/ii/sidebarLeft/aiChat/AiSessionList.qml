import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    signal closeRequested()

    color: Appearance.colors.colLayer1Base
    radius: Appearance.rounding.normal

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.maximumHeight: implicitHeight
            spacing: 6

            AiMessageControlButton {
                buttonIcon: "arrow_back"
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
                    Ai.newSession();
                    root.closeRequested();
                }
            }
        }

        StyledListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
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
    }
}
