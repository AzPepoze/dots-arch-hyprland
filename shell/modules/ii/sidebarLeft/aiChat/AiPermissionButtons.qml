import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    signal decided(string decision)

    spacing: 6

    Item { Layout.fillWidth: true }

    RippleButton {
        implicitHeight: 24
        buttonText: Translation.tr("Deny")
        colBackground: Appearance.colors.colLayer2
        onClicked: root.decided("reject")
    }

    RippleButton {
        implicitHeight: 24
        buttonText: Translation.tr("Allow")
        colBackground: Appearance.colors.colPrimary
        onClicked: root.decided("once")
    }
}
