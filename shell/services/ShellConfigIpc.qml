pragma ComponentBehavior: Bound

import qs.modules.common
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * IPC access to the shell config (Config.options) by dotted key, e.g. `bar.borderless`.
 * `qs -c shell ipc call shellConfig get <key>` and `... set <key> <value>`.
 */
Scope {
    id: root

    // ============================
    // Helpers
    // ============================
    function getNestedValue(nestedKey) {
        return nestedKey.split(".").reduce((obj, key) => obj?.[key], Config.options)
    }

    // ============================
    // Main logic
    // ============================
    function getShellConfig(key) {
        return JSON.stringify(root.getNestedValue(key) ?? null)
    }

    function setShellConfig(key, value) {
        Config.setNestedValue(key, value)
    }

    IpcHandler {
        target: "shellConfig"

        function get(key: string): string {
            return root.getShellConfig(key)
        }

        function set(key: string, valueText: string): void {
            root.setShellConfig(key, valueText)
        }
    }
}
