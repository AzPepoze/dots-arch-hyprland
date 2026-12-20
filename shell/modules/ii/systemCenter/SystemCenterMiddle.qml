import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    readonly property var player: MprisController.activePlayer
    readonly property string artUrl: root.player?.trackArtUrl ?? ""
    readonly property real progress: root.player && root.player.length > 0 ? root.player.position / root.player.length : 0
    readonly property int artSize: 96
    readonly property int artRadius: Appearance.rounding.small
    readonly property int clockSize: 72
    readonly property int clockSpacing: 16
    readonly property int playerPadding: 16
    readonly property int positionRefreshMs: 1000
    readonly property int playButtonSize: 44
    readonly property int sideButtonSize: 36
    readonly property real blurRadius: 64
    readonly property real blurOpacity: 0.25
    readonly property int centisecondsPerSecond: 100
    readonly property string timerIcon: "timer"
    readonly property string todoIcon: "checklist"
    readonly property int focusIconSize: 18
    readonly property int focusSpacing: 6
    readonly property string timerText: root.runningTimerText()
    readonly property string todoText: root.nextTodoText()
    readonly property string focusText: root.timerText !== "" ? root.timerText : root.todoText
    readonly property string focusIcon: root.timerText !== "" ? root.timerIcon : root.todoIcon

    spacing: 12

    Timer {
        interval: root.positionRefreshMs
        running: root.player?.isPlaying ?? false
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    // ============================
    // Helpers
    // ============================
    function clockText(seconds) {
        const minutes = Math.floor(seconds / 60)
        const rest = Math.floor(seconds % 60).toString().padStart(2, "0")
        return `${minutes}:${rest}`
    }

    function runningTimerText() {
        if (TimerService.pomodoroRunning) return TimerService.formatSeconds(TimerService.pomodoroSecondsLeft)
        if (TimerService.stopwatchRunning) return TimerService.formatSeconds(TimerService.stopwatchTime / root.centisecondsPerSecond)
        return ""
    }

    function nextTodoText() {
        const next = Todo.list.find(item => !item.done)
        return next?.content ?? ""
    }

    // ============================
    // Clock
    // ============================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: root.clockSpacing

            Item { Layout.fillWidth: true }
            StyledText {
                font.pixelSize: root.clockSize
                color: Appearance.colors.colOnLayer0
                text: DateTime.time
            }
            StyledText {
                font.pixelSize: Appearance.font.pixelSize.huge
                color: Appearance.colors.colSubtext
                text: DateTime.longDate
            }
            Item { Layout.fillWidth: true }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: root.focusText !== ""
            spacing: root.focusSpacing

            Item { Layout.fillWidth: true }
            MaterialSymbol {
                text: root.focusIcon
                iconSize: root.focusIconSize
                color: Appearance.colors.colSubtext
            }
            StyledText {
                Layout.maximumWidth: root.width - root.focusIconSize - root.focusSpacing
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: root.focusText
            }
            Item { Layout.fillWidth: true }
        }
    }

    // ============================
    // Calendar
    // ============================
    SystemCenterCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        scrolls: false

        SystemCenterCalendarView {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    // ============================
    // Media
    // ============================
    SystemCenterCard {
        id: mediaCard
        Layout.fillWidth: true
        padding: root.playerPadding
        topPadding: root.playerPadding
        scrollPadding: 0

        backdrop: [
            Image {
                id: artBlurSource
                anchors.fill: parent
                source: root.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            },
            FastBlur {
                id: artBlur
                anchors.fill: parent
                source: artBlurSource
                radius: root.blurRadius
                opacity: root.blurOpacity
                visible: root.artUrl !== ""

                layer.enabled: visible
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: artBlur.width
                        height: artBlur.height
                        radius: mediaCard.radius
                    }
                }
            }
        ]

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Item {
                id: art
                Layout.preferredWidth: root.artSize
                Layout.preferredHeight: root.artSize
                Layout.alignment: Qt.AlignTop

                Rectangle {
                    anchors.fill: parent
                    radius: root.artRadius
                    color: Appearance.colors.colSecondaryContainer
                }
                Image {
                    id: artImage
                    anchors.fill: parent
                    source: root.artUrl
                    fillMode: Image.PreserveAspectCrop
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: art.width
                            height: art.height
                            radius: root.artRadius
                        }
                    }
                }
                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.artUrl === ""
                    text: "music_note"
                    iconSize: 40
                    color: Appearance.colors.colOnSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.large
                    font.weight: Font.Bold
                    color: Appearance.colors.colOnLayer1
                    text: root.player?.trackTitle ?? ""
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colSubtext
                    text: root.player?.trackArtist ?? ""
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 10

                    StyledText {
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: root.clockText(root.player?.position ?? 0)
                    }
                    StyledProgressBar {
                        Layout.fillWidth: true
                        value: root.progress
                        highlightColor: Appearance.colors.colPrimary
                    }
                    StyledText {
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: root.clockText(root.player?.length ?? 0)
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 12

                RippleButton {
                    implicitWidth: root.sideButtonSize
                    implicitHeight: root.sideButtonSize
                    buttonRadius: root.sideButtonSize / 2
                    enabled: MprisController.canGoPrevious
                    onClicked: MprisController.previous()
                    contentItem: MaterialSymbol { text: "skip_previous"; fill: 1; iconSize: 24; color: Appearance.colors.colOnLayer1 }
                }
                RippleButton {
                    implicitWidth: root.playButtonSize
                    implicitHeight: root.playButtonSize
                    buttonRadius: root.playButtonSize / 2
                    enabled: MprisController.canTogglePlaying
                    onClicked: MprisController.togglePlaying()
                    colBackground: Appearance.colors.colPrimary
                    colBackgroundHover: Appearance.colors.colPrimaryHover
                    contentItem: MaterialSymbol { text: MprisController.isPlaying ? "pause" : "play_arrow"; fill: 1; iconSize: 24; color: Appearance.colors.colOnPrimary }
                }
                RippleButton {
                    implicitWidth: root.sideButtonSize
                    implicitHeight: root.sideButtonSize
                    buttonRadius: root.sideButtonSize / 2
                    enabled: MprisController.canGoNext
                    onClicked: MprisController.next()
                    contentItem: MaterialSymbol { text: "skip_next"; fill: 1; iconSize: 24; color: Appearance.colors.colOnLayer1 }
                }
            }
        }
    }
}
