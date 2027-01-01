import qs
import qs.services
import qs.modules.common
import qs.modules.common.models.quickToggles
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

MouseArea {
    id: root
    property color contentColor: Appearance.colors.colOnLayer1
    property bool contentColorOverridden: false
    signal styleEditorRequested()

    property bool vertical: Config.options.bar.vertical
    property bool isMaterial: Config.options.bar.cornerStyle === 3 || Config.options.bar.cornerStyle === 4
    readonly property var toggleModel: PowerProfilesToggle {}

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    implicitWidth: vertical
        ? Appearance.sizes.verticalBarWidth
        : Appearance.font.pixelSize.larger + 8
    implicitHeight: vertical
        ? Appearance.font.pixelSize.larger + 8
        : Appearance.sizes.barHeight

    onPressAndHold: mouse => {
        if (mouse.button === Qt.RightButton) root.styleEditorRequested();
    }

    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton) toggleModel.mainAction();
    }

    MaterialSymbol {
        anchors.centerIn: parent
        text: root.toggleModel.icon
        iconSize: Appearance.font.pixelSize.larger
        color: root.isMaterial
            ? Appearance.colors.colOnPrimaryContainer
            : root.contentColor
    }
}
