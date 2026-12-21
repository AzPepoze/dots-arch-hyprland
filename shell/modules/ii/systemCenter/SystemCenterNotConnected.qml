import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

/**
 * Shown in place of Google Calendar and Tasks when no Google account is linked or reading fails.
 */
ColumnLayout {
    id: root

    // ============================
    // Config
    // ============================
    readonly property var settingsCommand: ["gnome-control-center", "online-accounts"]
    readonly property var steps: [
        Translation.tr("1. Open <b>Settings → Online Accounts</b>"),
        Translation.tr("2. Add <b>Google</b>"),
        Translation.tr("3. Turn on <b>Calendar</b> and <b>Tasks</b>")
    ]
    readonly property int stepSpacing: 6
    readonly property int buttonSpacing: 10

    spacing: 14
    Layout.maximumWidth: parent.width

    // ============================
    // Helpers
    // ============================
    function askAiPrompt() {
        return Translation.tr("My Google Calendar/Tasks won't connect in the shell. Error: %1. Help me fix it.").arg(CalendarSync.error)
    }

    // ============================
    // Main logic
    // ============================
    function openSettings() {
        Quickshell.execDetached(root.settingsCommand)
    }

    function askAi() {
        if (typeof Ai.openWithPrompt === "function") Ai.openWithPrompt(root.askAiPrompt())
    }

    // ============================
    // Content
    // ============================
    StyledText {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.large
        font.weight: Font.Bold
        color: Appearance.colors.colOnLayer1
        text: Translation.tr("Google account not connected")
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.stepSpacing

        Repeater {
            model: root.steps
            delegate: StyledText {
                required property var modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignLeft
                wrapMode: Text.Wrap
                textFormat: Text.RichText
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: modelData
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.width
        spacing: root.buttonSpacing

        DialogButton {
            buttonText: Translation.tr("Open settings")
            onClicked: root.openSettings()
        }
        DialogButton {
            buttonText: Translation.tr("Ask AI to help")
            onClicked: root.askAi()
        }
    }
}
