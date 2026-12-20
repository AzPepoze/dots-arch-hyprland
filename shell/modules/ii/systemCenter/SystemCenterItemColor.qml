pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick

QtObject {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int barWidth: 4
    readonly property int hueCount: 360
    readonly property real fnvOffset: 2166136261
    readonly property int fnvPrime: 16777619
    readonly property real fillSaturation: 0.55
    readonly property real fillLightnessDark: 0.45
    readonly property real fillLightnessLight: 0.80
    readonly property real textSaturation: 0.3
    readonly property real textLightnessDark: 0.95
    readonly property real textLightnessLight: 0.20

    // ============================
    // Helpers
    // ============================
    function hashText(text) {
        let hash = root.fnvOffset
        for (let i = 0; i < text.length; i++) {
            hash = Math.imul(hash ^ text.charCodeAt(i), root.fnvPrime) >>> 0
        }
        return hash
    }

    function hueFor(name) {
        return root.hashText(name) % root.hueCount
    }

    // ============================
    // Main logic
    // ============================
    function colorFor(name) {
        const hue = root.hueFor(String(name ?? "")) / root.hueCount
        const isDark = Appearance.m3colors.darkmode
        const fillLightness = isDark ? root.fillLightnessDark : root.fillLightnessLight
        const textLightness = isDark ? root.textLightnessDark : root.textLightnessLight
        return {
            fill: Qt.hsla(hue, root.fillSaturation, fillLightness, 1),
            text: Qt.hsla(hue, root.textSaturation, textLightness, 1)
        }
    }
}
