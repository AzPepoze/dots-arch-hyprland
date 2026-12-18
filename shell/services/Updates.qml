pragma Singleton
import qs
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/*
 * System updates service. Currently only supports Arch.
 */
Singleton {
    id: root

    property bool available: false
    property alias checking: checkUpdatesProc.running
    property int count: 0
    property bool failed: false

    readonly property bool updateAdvised: available && count > Config.options.updates.adviseUpdateThreshold
    readonly property bool updateStronglyAdvised: available && count > Config.options.updates.stronglyAdviseUpdateThreshold

    function load() {}
    function refresh() {
        if (!available) return;
        print("[Updates] Checking for system updates")
        checkUpdatesProc.running = true;
    }

    Timer {
        interval: Config.options.updates.checkInterval * 60 * 1000
        repeat: true
        running: Config.ready && Config.options.updates.enableCheck
        onTriggered: {
            print("[Updates] Periodic update check due")
            root.refresh();
        }
    }

    Process {
        id: checkAvailabilityProc
        running: Config.ready && Config.options.updates.enableCheck
        command: ["which", "checkupdates"]
        onExited: (exitCode, exitStatus) => {
            root.available = (exitCode === 0);
            firstCheckTimer.start();
        }
    }

    Timer {
        id: firstCheckTimer
        interval: 60 * 1000
        onTriggered: root.refresh()
    }

    Process {
        id: checkUpdatesProc
        command: ["bash", "-c", "pacman_out=$(checkupdates 2>/dev/null); rc=$?; if [ $rc -ne 0 ] && [ $rc -ne 2 ]; then echo ERR; exit 0; fi; pacman=$(printf '%s\n' \"$pacman_out\" | grep -c .); if command -v yay >/dev/null 2>&1; then aur=$(yay -Qua 2>/dev/null | grep -c .); elif command -v paru >/dev/null 2>&1; then aur=$(paru -Qua 2>/dev/null | grep -c .); else aur=0; fi; echo $((pacman + aur))"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.applyCheckOutput(text.trim())
            }
        }
    }

    function applyCheckOutput(output) {
        const parsedCount = parseInt(output)
        root.failed = isNaN(parsedCount)
        if (!root.failed) root.count = parsedCount
    }

    IpcHandler {
        target: "updates"

        function refresh(): void {
            root.refresh()
        }
    }
}
