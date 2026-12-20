import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root

    required property string icon
    required property string valueText
    property var history: []
    property bool showGraph: true

    spacing: 14

    MaterialSymbol {
        text: root.icon
        iconSize: 22
        color: Appearance.colors.colOnLayer1
    }

    Graph {
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        visible: root.showGraph
        values: root.history
        color: Appearance.colors.colPrimary
    }

    StyledText {
        Layout.preferredWidth: 78
        horizontalAlignment: Text.AlignRight
        font.pixelSize: Appearance.font.pixelSize.larger
        color: Appearance.colors.colOnLayer1
        text: root.valueText
    }
}
