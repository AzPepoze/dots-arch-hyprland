import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

RowLayout {
    id: root

    spacing: 16

    // ============================
    // Helpers
    // ============================
    function percentText(value) {
        return `${Math.round(value * 100)}%`
    }

    function deviceIcon(type) {
        if (type === UPowerDeviceType.Mouse) return "mouse"
        if (type === UPowerDeviceType.Keyboard) return "keyboard"
        return "headphones"
    }

    // ============================
    // Main logic
    // ============================
    RowLayout {
        visible: Battery.available
        spacing: 4

        MaterialSymbol {
            text: Battery.isCharging ? "battery_charging_full" : "battery_5_bar"
            iconSize: 22
            color: Appearance.colors.colSubtext
        }
        StyledText {
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: root.percentText(Battery.percentage)
        }
    }

    Repeater {
        model: PeripheralBattery.devices
        delegate: RowLayout {
            required property var modelData
            spacing: 4

            MaterialSymbol {
                text: root.deviceIcon(modelData.type)
                iconSize: 18
                color: Appearance.colors.colSubtext
            }
            StyledText {
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: root.percentText(modelData.percentage)
            }
        }
    }
}
