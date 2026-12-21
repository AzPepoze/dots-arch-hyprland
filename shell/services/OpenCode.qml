pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

Singleton {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string workDir: FileUtils.trimFileProtocol(`${Directories.genericData}/quickshell/ai`)
    readonly property string pluginsDir: root.workDir + "/.opencode/plugins"
    readonly property string pluginSource: `${Quickshell.shellDir}/opencode/plugins/shell-tools.ts`
    readonly property string serverScript: `${Quickshell.shellDir}/scripts/ai/opencode-serve.sh`
    readonly property string pluginLink: root.pluginsDir + "/shell-tools.ts"
    readonly property string username: "opencode"
    readonly property int readyPollInterval: 500
    readonly property int readyMaxAttempts: 60
    readonly property int reconnectDelay: 2000
    readonly property string freePortCommand: "python3 -c 'import socket; s = socket.socket(); s.bind((\"127.0.0.1\", 0)); print(s.getsockname()[1])'"
    readonly property string passwordCommand: "head -c 24 /dev/urandom | base64 -w0"
    readonly property string authCommand: "printf 'opencode:%s' \"$pw\" | base64 -w0"
    // Prints "<port> <password> <base64 basic auth>" for the server to use.
    readonly property string credentialsScript: [
        "port=$(" + root.freePortCommand + ")",
        "pw=$(" + root.passwordCommand + ")",
        "auth=$(" + root.authCommand + ")",
        "printf '%s %s %s\\n' \"$port\" \"$pw\" \"$auth\""
    ].join("; ")

    // ============================
    // State
    // ============================
    property string baseUrl: ""
    property string authHeader: ""
    property bool ready: false
    property string serverError: ""
    property int readyAttempts: 0
    property var pendingRequests: []

    signal eventReceived(var event)

    // ============================
    // Helpers
    // ============================
    function parseJson(text) {
        if (!text) return null;
        try {
            return JSON.parse(text);
        } catch (error) {
            return null;
        }
    }

    function sendRequest(pending) {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            pending.onDone(xhr.status, root.parseJson(xhr.responseText));
        };
        xhr.open(pending.method, root.baseUrl + pending.path);
        xhr.setRequestHeader("Authorization", root.authHeader);
        if (pending.body === undefined) {
            xhr.send();
            return;
        }
        xhr.setRequestHeader("Content-Type", "application/json");
        xhr.send(JSON.stringify(pending.body));
    }

    // ============================
    // Main logic
    // ============================
    // Calls onDone(status, json) with status 0 when the server cannot be reached.
    function request(method, path, body, onDone) {
        const pending = { method: method, path: path, body: body, onDone: onDone ?? (() => {}) };
        if (root.serverError.length > 0) {
            pending.onDone(0, null);
            return;
        }
        if (root.ready) {
            root.sendRequest(pending);
            return;
        }
        root.pendingRequests = [...root.pendingRequests, pending];
    }

    function flushPendingRequests() {
        const queued = root.pendingRequests;
        root.pendingRequests = [];
        for (const pending of queued) root.sendRequest(pending);
    }

    function startServer(credentialsText) {
        const parts = credentialsText.trim().split(" ");
        root.baseUrl = `http://127.0.0.1:${parts[0]}`;
        root.authHeader = `Basic ${parts[2]}`;
        serverProcess.port = parts[0];
        serverProcess.password = parts[1];
        serverProcess.running = true;
    }

    function onReadyPoll(status) {
        if (status === 200) {
            root.ready = true;
            root.serverError = "";
            root.flushPendingRequests();
            eventProcess.running = true;
            return;
        }
        if (root.readyAttempts >= root.readyMaxAttempts) {
            root.serverError = "OpenCode server did not start";
            root.flushPendingRequests();
            return;
        }
        readyTimer.restart();
    }

    function pollReady() {
        root.readyAttempts += 1;
        root.sendRequest({ method: "GET", path: "/api/info", body: undefined, onDone: (status) => root.onReadyPoll(status) });
    }

    // The password reaches the server only through its environment, never its argv.
    // The shell pid lets the server's watchdog and plugin find this shell.
    function serverEnvironment(password) {
        return { OPENCODE_SERVER_PASSWORD: password, QS_SHELL_PID: String(Quickshell.processId) };
    }

    // SplitParser can hand over a line with the blank SSE separator still in front of it.
    function handleEventLine(line) {
        const text = line.trim();
        if (!text.startsWith("data: ")) return;
        const event = root.parseJson(text.slice("data: ".length));
        if (event) root.eventReceived(event);
    }

    Component.onCompleted: credentialsProcess.running = true

    // ============================
    // Processes
    // ============================
    Process {
        id: credentialsProcess
        command: ["bash", "-c", root.credentialsScript]
        stdout: StdioCollector {
            onStreamFinished: root.startServer(text)
        }
    }

    Process {
        id: serverProcess
        property string port: ""
        property string password: ""
        // The script links the shell's plugin into the server folder, so only the shell's chats load it,
        // and stops the server when the shell exits.
        command: ["bash", root.serverScript, root.pluginsDir, root.pluginSource, root.pluginLink, root.workDir, serverProcess.port]
        environment: root.serverEnvironment(serverProcess.password)
        onStarted: {
            root.readyAttempts = 0;
            readyTimer.restart();
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) console.warn("[OpenCode] server:", text.trim())
        }
    }

    Timer {
        id: readyTimer
        interval: root.readyPollInterval
        onTriggered: root.pollReady()
    }

    Process {
        id: eventProcess
        command: ["bash", "-c", "exec curl -sN -H \"Authorization: $OPENCODE_AUTH_HEADER\" \"$1/api/event\"", "opencode-events", root.baseUrl]
        environment: ({ OPENCODE_AUTH_HEADER: root.authHeader })
        stdout: SplitParser {
            onRead: line => root.handleEventLine(line)
        }
        onExited: reconnectTimer.restart()
    }

    Timer {
        id: reconnectTimer
        interval: root.reconnectDelay
        onTriggered: if (root.ready) eventProcess.running = true
    }
}
