pragma ComponentBehavior: Bound

import qs.modules.common
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * IPC access to the shell config (Config.options) by dotted key, e.g. `bar.borderless`.
 * `qs -c shell ipc call shellConfig get <key>` and `... set <key> <value>`.
 * A failure comes back as {"error": "..."}; the set call returns an empty string on success.
 */
Scope {
    id: root

    // ============================
    // Helpers
    // ============================
    function errorReply(message) {
        return JSON.stringify({ error: message });
    }

    function unknownKeyReply(key) {
        return root.errorReply(`Shell config: unknown key ${key}. Check the key name in ${Config.filePath}, then try again.`);
    }

    // Returns the value in the type of the current setting, or undefined when the text does not fit that type.
    function parseValue(current, valueText) {
        if (typeof current === "string") {
            return valueText;
        }
        let trimmed = valueText.trim();
        if (typeof current === "boolean") {
            if (trimmed === "true") {
                return true;
            }
            if (trimmed === "false") {
                return false;
            }
            return undefined;
        }
        let number = Number(trimmed);
        if (typeof current === "number" && trimmed !== "" && isFinite(number)) {
            return number;
        }
        return undefined;
    }

    // ============================
    // Main logic
    // ============================
    function getShellConfig(key) {
        let value = Config.findNestedValue(key);
        if (value === undefined) {
            return root.unknownKeyReply(key);
        }
        return JSON.stringify(value);
    }

    function setShellConfig(key, valueText) {
        let current = Config.findNestedValue(key);
        if (current === undefined) {
            return root.unknownKeyReply(key);
        }
        if (typeof current === "object") {
            return root.errorReply(`Shell config: ${key} is a group of settings, not one value. Set one of its keys instead, then try again.`);
        }
        let value = root.parseValue(current, valueText);
        if (value === undefined) {
            return root.errorReply(`Shell config: ${key} must be a ${typeof current} value, got "${valueText}". Set it to a ${typeof current} value and try again.`);
        }
        Config.assignNestedValue(key, value);
        return "";
    }

    IpcHandler {
        target: "shellConfig"

        function get(key: string): string {
            return root.getShellConfig(key);
        }

        function set(key: string, valueText: string): string {
            return root.setShellConfig(key, valueText);
        }
    }
}
