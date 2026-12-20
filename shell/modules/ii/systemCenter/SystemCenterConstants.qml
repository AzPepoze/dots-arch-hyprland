import QtQuick

QtObject {
    readonly property real leftWidthFraction: 0.24
    readonly property real rightWidthFraction: 0.28
    readonly property real dimOpacity: 0.45
    readonly property real scrimTopOpacity: 0.75
    readonly property real scrimBottomOpacity: 0.85
    readonly property int scrimDriftDuration: 9000
    readonly property int scrimHueDuration: 12000
    readonly property int exitDuration: 200

    readonly property int edgePadding: 32
    readonly property int columnGap: 16
}
