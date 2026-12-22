import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    property real startedAt: 0
    property real now: Date.now()
    readonly property int dotCount: 3
    readonly property int dotSize: 6
    readonly property int pulseDuration: 600
    readonly property int pulseStagger: 200
    readonly property int tickInterval: 1000
    readonly property int elapsedSeconds: Math.max(0, Math.floor((root.now - root.startedAt) / 1000))
    readonly property string modelName: Ai.currentModel?.name ?? Translation.tr("the model")

    spacing: 8

    function elapsedText() {
        if (root.elapsedSeconds < 60) return Translation.tr("%1s").arg(root.elapsedSeconds);
        return StringUtils.friendlyTimeForSeconds(root.elapsedSeconds);
    }

    Timer {
        interval: root.tickInterval
        repeat: true
        triggeredOnStart: true
        running: root.visible
        onTriggered: root.now = Date.now()
    }

    Row {
        spacing: 4

        Repeater {
            model: root.dotCount

            delegate: Rectangle {
                id: dot
                required property int index
                width: root.dotSize
                height: root.dotSize
                radius: root.dotSize / 2
                color: Appearance.colors.colPrimary
                opacity: 0.2

                SequentialAnimation {
                    running: root.visible
                    PauseAnimation { duration: dot.index * root.pulseStagger }
                    SequentialAnimation {
                        loops: Animation.Infinite
                        NumberAnimation { target: dot; property: "opacity"; from: 0.2; to: 1; duration: root.pulseDuration }
                        NumberAnimation { target: dot; property: "opacity"; from: 1; to: 0.2; duration: root.pulseDuration }
                    }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignLeft
        elide: Text.ElideMiddle // keeps the timer visible after a long model name
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: `${Translation.tr("Waiting for %1").arg(root.modelName)}  ${root.elapsedText()}`
    }
}
