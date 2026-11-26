pragma Singleton

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string killDialogQmlPath: FileUtils.trimFileProtocol(Quickshell.shellPath("killDialog.qml"))

    function load() {
        // dummy to force init
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready) checkConflictsProc.running = true
        }
    }

    Process {
        id: checkConflictsProc
        // NOTE: kded6 is deliberately NOT killed here. It hosts bluedevil
        // (the BlueZ agent); killing it on every shell restart powers down
        // hci0 and drops the active Bluetooth audio transport.
        command: ["bash", "-c", `echo "$(pidof mako dunst)"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const conflictingNotifications = this.text.trim().length > 0;
                var openDialog = false;
                if (conflictingNotifications) {
                    if (!Config.options.conflictKiller.autoKillNotificationDaemons) openDialog = true;
                    else Quickshell.execDetached(["killall", "mako", "dunst"])
                }
                if (openDialog) {
                    Quickshell.execDetached(["qs", "-p", root.killDialogQmlPath])
                }
            }
        }
    }
}
