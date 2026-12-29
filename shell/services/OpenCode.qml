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
    readonly property string configSource: `${Quickshell.shellDir}/opencode/opencode.json`
    readonly property string serverScript: `${Quickshell.shellDir}/scripts/ai/opencode-serve.sh`
    readonly property var restartDelays: [2000, 5000, 10000, 30000]
    readonly property string pluginLink: root.pluginsDir + "/shell-tools.ts"
    readonly property string username: "opencode"
    readonly property int readyPollInterval: 500
    readonly property int readyMaxAttempts: 60
    readonly property int reconnectDelay: 2000
    readonly property int requestTimeout: 30000
    readonly property int timeoutStatus: -1
    readonly property int eventFailureLimit: 3
    readonly property var unlimitedRequestPattern: /\/(prompt|command|compact)$/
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
    property int eventFailures: 0
    property var pendingRequests: []
    property int restartAttempts: 0
    property bool stopRequested: false
    property bool restartWanted: false
    property bool replying: false

    signal eventReceived(var event)
    signal eventsFailed(string text)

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

    function withDetail(message, detail) {
        const trimmed = (detail ?? "").trim();
        if (trimmed.length === 0) return message;
        return Translation.tr("%1 Detail: %2").arg(message).arg(trimmed);
    }

    function timeoutFor(path) {
        return root.unlimitedRequestPattern.test(path) ? 0 : root.requestTimeout;
    }

    function doneStatus(xhr, startedAt) {
        const timedOut = xhr.timeout > 0 && xhr.status === 0 && Date.now() - startedAt >= xhr.timeout;
        return timedOut ? root.timeoutStatus : xhr.status;
    }

    function sendRequest(pending) {
        const xhr = new XMLHttpRequest();
        const startedAt = Date.now();
        xhr.timeout = root.timeoutFor(pending.path);
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            pending.onDone(root.doneStatus(xhr, startedAt), root.parseJson(xhr.responseText));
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

    function failServer(message, detail) {
        root.serverError = root.withDetail(message, detail);
        root.flushPendingRequests();
    }

    function startServer(credentialsText) {
        const parts = credentialsText.trim().split(" ");
        if (parts.length !== 3 || parts.some(part => part.length === 0)) {
            const message = Translation.tr("Could not prepare the OpenCode server: no free port or password was made. Install python3 and coreutils. It retries by itself.");
            root.failServer(message, credentialsError.text);
            root.scheduleRestart();
            return;
        }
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
            root.restartAttempts = 0;
            root.flushPendingRequests();
            eventProcess.running = true;
            return;
        }
        if (root.readyAttempts >= root.readyMaxAttempts) {
            const seconds = root.readyMaxAttempts * root.readyPollInterval / 1000;
            const message = Translation.tr("OpenCode server did not answer within %1 seconds. It retries by itself.").arg(seconds);
            root.failServer(message, serverOutput.text);
            root.stopServer();
            return;
        }
        readyTimer.restart();
    }

    function pollReady() {
        root.readyAttempts += 1;
        root.sendRequest({ method: "GET", path: "/api/info", body: undefined, onDone: (status) => root.onReadyPoll(status) });
    }

    function stopServer() {
        root.stopRequested = true;
        serverProcess.running = false;
    }

    function scheduleRestart() {
        const lastDelay = root.restartDelays.length - 1;
        restartTimer.interval = root.restartDelays[Math.min(root.restartAttempts, lastDelay)];
        root.restartAttempts += 1;
        restartTimer.restart();
    }

    function requestRestart() {
        root.restartWanted = true;
        root.applyWantedRestart();
    }

    // Waits for a reply to end, so an edited config never cuts one off.
    function applyWantedRestart() {
        if (!root.restartWanted || root.replying) return;
        root.restartWanted = false;
        if (!serverProcess.running) return;
        root.restartAttempts = 0;
        root.stopServer();
    }

    function onServerExited(exitCode) {
        root.ready = false;
        readyTimer.stop();
        if (!root.stopRequested) {
            const message = Translation.tr("OpenCode server stopped with exit code %1. It retries by itself.").arg(exitCode);
            root.failServer(message, serverOutput.text);
        }
        root.stopRequested = false;
        root.scheduleRestart();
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
        if (!event) return root.noteEventFailure(`bad event line: ${text}`);
        root.eventFailures = 0;
        root.eventReceived(event);
    }

    function noteEventFailure(detail) {
        root.eventFailures += 1;
        console.warn("[OpenCode] event stream:", detail);
        if (root.eventFailures !== root.eventFailureLimit) return;
        const message = Translation.tr("The OpenCode event stream keeps failing, so the chat may not update live. It retries by itself.");
        root.eventsFailed(root.withDetail(message, detail));
    }

    Component.onCompleted: credentialsProcess.running = true
    onReplyingChanged: root.applyWantedRestart()

    // ============================
    // Processes
    // ============================
    FileView {
        path: FileUtils.trimFileProtocol(root.configSource)
        watchChanges: true
        onFileChanged: {
            reload();
            root.requestRestart();
        }
    }

    FileView {
        path: FileUtils.trimFileProtocol(root.pluginSource)
        watchChanges: true
        onFileChanged: {
            reload();
            root.requestRestart();
        }
    }

    Process {
        id: credentialsProcess
        command: ["bash", "-c", root.credentialsScript]
        stdout: StdioCollector {
            onStreamFinished: root.startServer(text)
        }
        stderr: StdioCollector { id: credentialsError }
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
        onExited: exitCode => root.onServerExited(exitCode)
        stderr: StdioCollector {
            id: serverOutput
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
        command: ["bash", "-c", "exec curl -sSN -H \"Authorization: $OPENCODE_AUTH_HEADER\" \"$1/api/event\"", "opencode-events", root.baseUrl]
        environment: ({ OPENCODE_AUTH_HEADER: root.authHeader })
        stdout: SplitParser {
            onRead: line => root.handleEventLine(line)
        }
        stderr: StdioCollector { id: eventError }
        onExited: exitCode => {
            root.noteEventFailure(`stream ended with exit code ${exitCode}: ${eventError.text.trim()}`);
            reconnectTimer.restart();
        }
    }

    Timer {
        id: reconnectTimer
        interval: root.reconnectDelay
        onTriggered: if (root.ready) eventProcess.running = true
    }

    Timer {
        id: restartTimer
        onTriggered: credentialsProcess.running = true
    }
}
