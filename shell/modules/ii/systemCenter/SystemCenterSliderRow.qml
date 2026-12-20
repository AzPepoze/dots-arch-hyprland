import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root

    required property string icon
    property real value: 0
    property bool sliderEnabled: true
    readonly property int percentScale: 100

    signal moved(real newValue)

    spacing: 14

    MaterialSymbol {
        text: root.icon
        iconSize: 22
        color: Appearance.colors.colOnLayer1
    }
    StyledSlider {
        id: slider
        Layout.fillWidth: true
        enabled: root.sliderEnabled
        configuration: StyledSlider.Configuration.S
        value: root.value
        onMoved: root.moved(slider.value)
    }
    StyledText {
        Layout.preferredWidth: 48
        horizontalAlignment: Text.AlignRight
        color: Appearance.colors.colOnLayer1
        text: `${Math.round(slider.value * root.percentScale)}`
    }
}
