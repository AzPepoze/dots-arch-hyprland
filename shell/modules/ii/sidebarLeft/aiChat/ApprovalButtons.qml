import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: root
    signal approved()
    signal rejected()

    Item { Layout.fillWidth: true }

    ButtonGroup {
        GroupButton {
            contentItem: StyledText {
                text: Translation.tr("Reject")
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer2
            }
            onClicked: root.rejected()
        }
        GroupButton {
            toggled: true
            contentItem: StyledText {
                text: Translation.tr("Approve")
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnPrimary
            }
            onClicked: root.approved()
        }
    }
}
