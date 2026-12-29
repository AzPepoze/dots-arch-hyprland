import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

/**
 * Shown in place of Google Calendar and Tasks when no Google account is linked or reading fails.
 */
StyledFlickable {
    id: root

    // ============================
    // Config
    // ============================
    property bool compact: false
    readonly property var settingsCommand: ["gnome-control-center", "online-accounts"]
    readonly property var steps: [
        Translation.tr("1. Open <b>Settings → Online Accounts</b>"),
        Translation.tr("2. Add <b>Google</b>"),
        Translation.tr("3. Turn on <b>Calendar</b> and <b>Tasks</b>")
    ]
    readonly property int stepSpacing: 6
    readonly property int columnSpacing: root.compact ? 7 : 14
    readonly property int buttonSpacing: 10
    property string settingsError: ""

    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true

    // ============================
    // Helpers
    // ============================
    function titleText() {
        if (CalendarSync.errorKind === "missing_package") return Translation.tr("Calendar packages not installed")
        if (CalendarSync.errorKind === "other") return Translation.tr("Calendar error")
        return Translation.tr("Google account not connected")
    }

    function settingsFailureText(detail) {
        return Translation.tr("Could not open Online Accounts. Check that gnome-control-center is installed. (detail: %1)").arg(detail)
    }

    function errorReason() {
        if (CalendarSync.error !== "") return CalendarSync.error
        return Translation.tr("no Google account found in Online Accounts")
    }

    function askAiPrompt() {
        return Translation.tr("My Google Calendar/Tasks won't connect in the shell. Error: %1. Help me fix it.").arg(root.errorReason())
    }

    // ============================
    // Main logic
    // ============================
    function openSettings() {
        root.settingsError = ""
        settingsProcess.running = true
    }

    function askAi() {
        Ai.openWithPrompt(root.askAiPrompt())
    }

    // sh reports a missing program as an exit code, which Process alone does not.
    Process {
        id: settingsProcess
        command: ["sh", "-c", "exec \"$@\"", "sh", ...root.settingsCommand]
        environment: ({ XDG_CURRENT_DESKTOP: "GNOME" })
        stderr: StdioCollector {
            id: settingsStderr
        }
        onExited: exitCode => {
            if (exitCode !== 0) root.settingsError = root.settingsFailureText(settingsStderr.text.trim() || `exit code ${exitCode}`)
        }
    }

    // ============================
    // Content
    // ============================
    ColumnLayout {
        id: content
        width: root.width
        spacing: root.columnSpacing

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: root.compact ? Text.NoWrap : Text.Wrap
            elide: root.compact ? Text.ElideRight : Text.ElideNone
            font.pixelSize: root.compact ? Appearance.font.pixelSize.normal : Appearance.font.pixelSize.large
            font.weight: Font.Bold
            color: Appearance.colors.colOnLayer1
            text: root.titleText()
        }

        StyledText {
            visible: text !== ""
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colError
            text: [CalendarSync.error, root.settingsError].filter(line => line !== "").join("\n")
        }

        StyledText {
            visible: root.compact
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: Translation.tr("Set it up in the calendar card.")
        }

        ColumnLayout {
            visible: !root.compact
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

        Flow {
            Layout.alignment: Qt.AlignHCenter
            spacing: root.buttonSpacing

            DialogButton {
                visible: !root.compact
                buttonText: Translation.tr("Open settings")
                onClicked: root.openSettings()
            }
            DialogButton {
                visible: !root.compact
                buttonText: Translation.tr("Ask AI to help")
                onClicked: root.askAi()
            }
            RippleButtonWithIcon {
                visible: root.compact
                materialIcon: "settings"
                mainText: Translation.tr("Settings")
                onClicked: root.openSettings()
            }
            RippleButtonWithIcon {
                visible: root.compact
                materialIcon: "auto_awesome"
                mainText: Translation.tr("Ask AI")
                onClicked: root.askAi()
            }
        }
    }
}
