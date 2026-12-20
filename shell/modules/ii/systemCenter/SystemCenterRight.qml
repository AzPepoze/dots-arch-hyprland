import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    readonly property int identityPadding: 12

    spacing: 12

    // ============================
    // Identity
    // ============================
    SystemCenterCard {
        Layout.fillWidth: true
        padding: root.identityPadding
        topPadding: root.identityPadding
        scrolls: false

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            MaterialSymbol {
                text: "schedule"
                iconSize: 22
                color: Appearance.colors.colOnLayer1
            }
            StyledText {
                font.pixelSize: Appearance.font.pixelSize.normal
                color: Appearance.colors.colOnLayer1
                text: `${Translation.tr("Up")} ${DateTime.uptime}`
            }
            Item { Layout.fillWidth: true }
            MaterialSymbol {
                visible: Privacy.micActive
                text: "mic"
                iconSize: 22
                color: Appearance.colors.colPrimary
            }
            MaterialSymbol {
                visible: Privacy.screenSharing
                text: "screen_share"
                iconSize: 22
                color: Appearance.colors.colPrimary
            }
        }

        SystemCenterBattery {
            Layout.fillWidth: true
        }
    }

    // ============================
    // Usage heatmap
    // ============================
    SystemCenterCard {
        Layout.fillWidth: true
        title: Translation.tr("Usage")
        icon: "grid_view"
        headerTrailing: `${Math.round(PcUsage.totalThisYear)} h`

        SystemCenterHeatmap {
            Layout.fillWidth: true
        }
    }

    // ============================
    // Time tabs (calendar, todo, timer, stopwatch, notes, notifications)
    // ============================
    SystemCenterCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        scrolls: false

        SystemCenterTimeTabs {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
