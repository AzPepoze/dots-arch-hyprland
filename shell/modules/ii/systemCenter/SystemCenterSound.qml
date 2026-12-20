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
    property bool isOutputTab: true

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 18

        SystemCenterTab {
            text: Translation.tr("Output")
            selected: root.isOutputTab
            onClicked: root.isOutputTab = true
        }
        SystemCenterTab {
            text: Translation.tr("Input")
            selected: !root.isOutputTab
            onClicked: root.isOutputTab = false
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.isOutputTab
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
        visible: !root.isOutputTab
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
