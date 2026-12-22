import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.systemCenter
import qs.modules.ii.sidebarRight.volumeMixer
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property var screen

    spacing: 8

    UnderlineTabBar {
        id: tabBar
        tabs: [{ name: Translation.tr("Output") }, { name: Translation.tr("Input") }]
    }

    FadingTabStack {
        Layout.fillWidth: true
        Layout.fillHeight: true
        targetIndex: tabBar.currentIndex

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            SystemCenterSliderRow {
                Layout.fillWidth: true
                icon: "volume_up"
                sliderEnabled: Boolean(Audio.sink)
                value: Audio.sink?.audio?.volume ?? 0
                onMoved: newValue => {
                    Audio.sink.audio.volume = newValue;
                }
            }
            VolumeDialogContent {
                Layout.fillWidth: true
                Layout.fillHeight: true
                isSink: true
                compact: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            SystemCenterSliderRow {
                Layout.fillWidth: true
                icon: "mic"
                sliderEnabled: Boolean(Audio.source)
                value: Audio.source?.audio?.volume ?? 0
                onMoved: newValue => {
                    Audio.source.audio.volume = newValue;
                }
            }
            VolumeDialogContent {
                Layout.fillWidth: true
                Layout.fillHeight: true
                isSink: false
                compact: true
            }
        }
    }
}
