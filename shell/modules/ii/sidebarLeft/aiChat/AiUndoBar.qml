import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    readonly property int rowHeight: 40
    readonly property int sideMargin: 12
    readonly property int actionHeight: 24

    implicitHeight: column.implicitHeight
    color: Appearance.colors.colLayer2
    radius: Appearance.rounding.normal

    // ============================
    // Helpers
    // ============================
    function summaryOf(record) {
        const summary = String(record.summary ?? "");
        return summary.length > 0 ? summary : Translation.tr("(no title)");
    }

    function actionText(record) {
        const title = root.summaryOf(record);
        const templates = {
            add: Translation.tr("Added \"%1\"").arg(title),
            update: Translation.tr("Changed \"%1\"").arg(title),
            delete: Translation.tr("Deleted \"%1\"").arg(title),
            complete: Translation.tr("Marked \"%1\" as done").arg(title)
        };
        return templates[record.action] ?? title;
    }

    // ============================
    // Main logic
    // ============================
    function bannerText() {
        if (AiUndo.latest === null) return "";
        if (AiUndo.running) return Translation.tr("Undoing…");
        return root.actionText(AiUndo.latest);
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.leftMargin: root.sideMargin
        anchors.rightMargin: root.sideMargin
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.rowHeight
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer2
                text: root.bannerText()
            }

            RippleButton {
                id: undoButton
                implicitHeight: root.actionHeight
                buttonText: Translation.tr("Undo")
                enabled: !AiUndo.running
                colBackground: Appearance.colors.colPrimary
                colBackgroundHover: Appearance.colors.colPrimaryHover
                colRipple: Appearance.colors.colPrimaryActive
                onClicked: AiUndo.undo()

                contentItem: StyledText {
                    color: Appearance.colors.colOnPrimary
                    text: undoButton.buttonText
                }
            }

            AiMessageControlButton {
                buttonIcon: "close"
                onClicked: AiUndo.dismiss()
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: AiUndo.errorText.length > 0
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.m3colors.m3error
            text: AiUndo.errorText
        }
    }
}
