import QtQuick

QtObject {
    readonly property int columns: 6
    readonly property int rows: 5
    readonly property int iconSize: 56
    readonly property int searchWidth: 420
    readonly property int searchHeight: 44
    readonly property int edgePaddingHorizontal: 96
    readonly property int edgePaddingVertical: 40
    readonly property int sectionGap: 24
    readonly property int tileMargin: 4
    readonly property int tilePadding: 6
    readonly property int iconNameGap: 6
    readonly property int searchIconInset: 14
    readonly property int dotSize: 8
    readonly property int dotGap: 10
    readonly property int slideDuration: 300
    readonly property int wheelCooldown: 200

    // Light on the dark scrim in both themes, so it does not follow the theme's surface colours
    readonly property color tileTextColor: "#F2F2F2"
    readonly property color hoverColor: Qt.rgba(1, 1, 1, 0.12)
    readonly property color inactiveDotColor: Qt.rgba(1, 1, 1, 0.35)
}
