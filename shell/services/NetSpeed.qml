pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Network throughput from /proc/net/dev, summed over all non-loopback interfaces.
 * Speeds are MB/s (1 MB = 1e6 bytes); history keeps the last samples as {rx, tx}.
 */
Singleton {
    id: root

    readonly property int intervalMs: 1000
    readonly property int sampleCount: 40
    readonly property real bytesPerMb: 1000000

    property real rxSpeed: 0
    property real txSpeed: 0
    property var history: []

    property real previousRx: -1
    property real previousTx: -1
    property real previousTime: 0

    // ============================
    // Helpers
    // ============================
    function sumInterfaces(text) {
        const totals = { rx: 0, tx: 0 }
        const lines = text.split("\n").slice(2)
        for (const line of lines) {
            const parts = line.split(":")
            if (parts.length < 2) continue
            const name = parts[0].trim()
            if (name === "lo" || name === "") continue
            const fields = parts[1].trim().split(/\s+/)
            totals.rx += Number(fields[0])
            totals.tx += Number(fields[8])
        }
        return totals
    }

    function speedMbPerSecond(deltaBytes, deltaMs) {
        if (deltaMs <= 0 || deltaBytes < 0) return 0
        return (deltaBytes / root.bytesPerMb) / (deltaMs / 1000)
    }

    function pushSample(sample) {
        const next = [...root.history, sample]
        if (next.length > root.sampleCount) next.shift()
        root.history = next
    }

    // ============================
    // Main logic
    // ============================
    function readSample(text) {
        const now = Date.now()
        const totals = root.sumInterfaces(text)
        if (root.previousRx >= 0) {
            const deltaMs = now - root.previousTime
            root.rxSpeed = root.speedMbPerSecond(totals.rx - root.previousRx, deltaMs)
            root.txSpeed = root.speedMbPerSecond(totals.tx - root.previousTx, deltaMs)
            root.pushSample({ rx: root.rxSpeed, tx: root.txSpeed })
        }
        root.previousRx = totals.rx
        root.previousTx = totals.tx
        root.previousTime = now
    }

    FileView {
        id: netDevFile
        path: "/proc/net/dev"
        printErrors: false
        onLoaded: root.readSample(netDevFile.text())
    }

    Timer {
        interval: root.intervalMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: netDevFile.reload()
    }
}
