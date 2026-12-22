import qs.modules.common
import qs.modules.common.widgets
import QtQuick

MaterialSymbol {
    id: root
    iconSize: Appearance.font.pixelSize.small
    color: Appearance.colors.colSubtext
    text: "progress_activity"

    RotationAnimation on rotation {
        from: 0
        to: 360
        duration: 1000
        loops: Animation.Infinite
        running: root.visible
    }
}
