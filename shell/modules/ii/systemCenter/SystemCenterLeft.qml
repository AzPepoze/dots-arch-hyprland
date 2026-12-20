import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: root

    required property var screen
    readonly property int historyLength: 40
    readonly property real netFullScaleMb: 10
    readonly property real percentScale: 100

    spacing: 12

    // ============================
    // State
    // ============================
    property string gpuBusyPath: ""
    property list<real> gpuHistory: []
    property real gpuUsage: 0
    property var cpuUsageHistory: ResourceUsage.cpuUsageHistory
    property var memoryUsageHistory: ResourceUsage.memoryUsageHistory
    property var netHistory: NetSpeed.history.map(sample => Math.min(1, (sample.rx + sample.tx) / root.netFullScaleMb))

    // ============================
    // Helpers
    // ============================
    function percentText(value) {
        return `${Math.round(value * root.percentScale)}%`
    }

    function netText() {
        return `${(NetSpeed.rxSpeed + NetSpeed.txSpeed).toFixed(1)} MB/s`
    }

    function pushGpuSample(percent) {
        root.gpuUsage = percent / root.percentScale
        const next = [...root.gpuHistory, root.gpuUsage]
        if (next.length > root.historyLength) next.shift()
        root.gpuHistory = next
    }

    // ============================
    // Main logic
    // ============================
    Process {
        id: gpuFinder
        command: ["sh", "-c", "for d in /sys/class/drm/card[0-9]*/device; do if [ \"$(basename \"$(readlink -f \"$d/driver\")\")\" = amdgpu ]; then echo \"$d/gpu_busy_percent\"; break; fi; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.gpuBusyPath = this.text.trim()
        }
    }

    FileView {
        id: gpuFile
        path: root.gpuBusyPath
        printErrors: false
        onLoaded: root.pushGpuSample(Number(gpuFile.text().trim()))
    }

    Timer {
        interval: 1000
        running: root.gpuBusyPath !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: gpuFile.reload()
    }

    // ============================
    // Cards
    // ============================
    SystemCenterCard {
        Layout.fillWidth: true
        title: Translation.tr("System")
        icon: "monitor"

        SystemCenterStatRow {
            Layout.fillWidth: true
            icon: "developer_board"
            valueText: root.percentText(ResourceUsage.cpuUsage)
            history: root.cpuUsageHistory
        }
        SystemCenterStatRow {
            Layout.fillWidth: true
            icon: "memory"
            valueText: ResourceUsage.kbToGbString(ResourceUsage.memoryUsed)
            history: root.memoryUsageHistory
        }
        SystemCenterStatRow {
            Layout.fillWidth: true
            visible: root.gpuBusyPath !== ""
            icon: "videogame_asset"
            valueText: root.percentText(root.gpuUsage)
            history: root.gpuHistory
        }
        SystemCenterStatRow {
            Layout.fillWidth: true
            icon: "swap_vert"
            valueText: root.netText()
            history: root.netHistory
        }
    }

    SystemCenterCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: Translation.tr("Sound")
        icon: "volume_up"
        scrolls: false

        SystemCenterSound {
            Layout.fillWidth: true
            Layout.fillHeight: true
            screen: root.screen
        }
    }
}
