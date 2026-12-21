pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import Quickshell
import QtQuick

Singleton {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int sessionListLimit: 100
    readonly property int messageListLimit: 200
    readonly property int refreshThrottle: 150
    readonly property int modelRetryInterval: 2000
    readonly property int modelRetryMaxTries: 15

    // ============================
    // Types
    // ============================
    // Message: { id, role: "user" | "assistant", text, parts: [text | tool parts] }
    // Tool part: { type: "tool", id, name, status, input, output, error }
    // Session: { id, title, updated, busy }
    // Model: { ref: { id, providerID }, providerName, name, context }

    // ============================
    // State
    // ============================
    property var sessions: []
    property string currentSessionId: ""
    property var currentSession: null
    property var messages: []
    property var permissions: []
    property var models: []
    property var defaultModelRef: null
    property int modelRetryTries: 0
    property var nextSessionModelRef: null
    property string pendingPrompt: ""
    property string lastError: ""

    readonly property bool serverReady: OpenCode.ready
    readonly property string serverError: OpenCode.serverError
    readonly property bool busy: root.isSessionBusy(root.currentSession)
    readonly property var currentModelRef: root.pickCurrentModelRef()

    signal promptRequested(string text)

    // ============================
    // Helpers
    // ============================
    function isSessionBusy(session) {
        const time = session?.time ?? {};
        if (time.busy === undefined) return false;
        return time.idle === undefined || time.idle < time.busy;
    }

    // The open session's model, else the model picked for the next session, else the default.
    function pickCurrentModelRef() {
        const sessionModel = root.currentSession?.model;
        if (sessionModel) return sessionModel;
        if (root.nextSessionModelRef) return root.nextSessionModelRef;
        return root.defaultModelRef;
    }

    function sessionSummary(session) {
        return {
            id: session.id,
            title: session.title ?? "",
            updated: session.time?.updated ?? 0,
            busy: root.isSessionBusy(session)
        };
    }

    function setError(status, json) {
        if (status === 0) {
            root.lastError = "OpenCode server is not reachable";
            return;
        }
        root.lastError = json?.message ?? `Request failed (${status})`;
    }

    function clearSelection() {
        root.currentSessionId = "";
        root.currentSession = null;
        root.messages = [];
        root.permissions = [];
        Persistent.states.ai.sessionId = "";
    }

    // ============================
    // Message normalizing
    // ============================
    function normalizeToolPart(part) {
        return {
            type: "tool",
            id: part.id,
            name: part.name,
            status: part.state?.status ?? "running",
            input: part.state?.input ?? {},
            output: part.state?.content ?? [],
            error: part.state?.error?.message ?? ""
        };
    }

    function normalizePart(part) {
        if (part.type === "text") return { type: "text", text: part.text };
        if (part.type === "tool") return root.normalizeToolPart(part);
        return null;
    }

    function normalizeMessage(raw) {
        if (raw.type === "user") return { id: raw.id, role: "user", text: raw.text, parts: [] };
        if (raw.type !== "assistant") return null;
        const parts = (raw.content ?? []).map(part => root.normalizePart(part)).filter(part => part !== null);
        return { id: raw.id, role: "assistant", text: "", parts: parts };
    }

    // ============================
    // Refresh (reads from OpenCode)
    // ============================
    function refreshSessions() {
        OpenCode.request("GET", `/api/session?limit=${root.sessionListLimit}&order=desc`, undefined, (status, json) => {
            if (status !== 200) return root.setError(status, json);
            const list = json.data.map(session => root.sessionSummary(session));
            root.sessions = list.sort((first, second) => second.updated - first.updated);
        });
    }

    function refreshCurrentSession() {
        if (root.currentSessionId === "") return;
        OpenCode.request("GET", `/api/session/${root.currentSessionId}`, undefined, (status, json) => {
            if (status === 404) return root.clearSelection();
            if (status !== 200) return root.setError(status, json);
            root.currentSession = json.data;
        });
        root.refreshMessages();
        root.refreshPermissions();
    }

    function refreshMessages() {
        const path = `/api/session/${root.currentSessionId}/message?order=asc&limit=${root.messageListLimit}`;
        OpenCode.request("GET", path, undefined, (status, json) => {
            if (status !== 200) return root.setError(status, json);
            root.messages = json.data.map(raw => root.normalizeMessage(raw)).filter(message => message !== null);
        });
    }

    function refreshPermissions() {
        OpenCode.request("GET", `/api/session/${root.currentSessionId}/permission`, undefined, (status, json) => {
            if (status === 200) root.permissions = json.data;
        });
    }

    function refreshAll() {
        root.refreshSessions();
        if (root.currentSessionId !== "") root.refreshCurrentSession();
    }

    function refreshModels() {
        OpenCode.request("GET", "/api/provider", undefined, (providerStatus, providerJson) => {
            const names = {};
            for (const provider of providerJson?.data ?? []) names[provider.id] = provider.name;
            OpenCode.request("GET", "/api/model", undefined, (status, json) => {
                if (status !== 200) return root.setError(status, json);
                root.models = json.data.map(model => root.modelEntry(model, names[model.providerID] ?? model.providerID));
            });
        });
        OpenCode.request("GET", "/api/model/default", undefined, (status, json) => {
            if (status === 200 && json.data) root.defaultModelRef = { id: json.data.id, providerID: json.data.providerID };
        });
    }

    function modelEntry(model, providerName) {
        return {
            ref: { id: model.id, providerID: model.providerID },
            providerName: providerName,
            name: model.name,
            context: model.limit?.context ?? 0
        };
    }

    // ============================
    // Sessions
    // ============================
    function selectSession(sessionId) {
        root.currentSessionId = sessionId;
        root.currentSession = null;
        root.messages = [];
        root.permissions = [];
        root.lastError = "";
        Persistent.states.ai.sessionId = sessionId;
        root.refreshCurrentSession();
    }

    function newSession(onCreated) {
        const body = root.nextSessionModelRef ? { model: root.nextSessionModelRef } : {};
        OpenCode.request("POST", "/api/session", body, (status, json) => {
            if (status !== 200) return root.setError(status, json);
            root.nextSessionModelRef = null;
            root.selectSession(json.data.id);
            root.refreshSessions();
            onCreated?.(json.data.id);
        });
    }

    function renameSession(sessionId, title) {
        OpenCode.request("PATCH", `/api/session/${sessionId}`, { title: title }, (status, json) => {
            if (status !== 204 && status !== 200) return root.setError(status, json);
            root.refreshSessions();
            if (sessionId === root.currentSessionId) root.refreshCurrentSession();
        });
    }

    function deleteSession(sessionId) {
        OpenCode.request("DELETE", `/api/session/${sessionId}`, undefined, (status, json) => {
            if (status !== 204 && status !== 200 && status !== 404) return root.setError(status, json);
            if (sessionId === root.currentSessionId) root.clearSelection();
            root.refreshSessions();
        });
    }

    function chooseModel(modelRef) {
        if (root.currentSessionId === "") {
            root.nextSessionModelRef = modelRef;
            return;
        }
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/model`, { model: modelRef }, (status, json) => {
            if (status !== 200 && status !== 204) return root.setError(status, json);
            root.refreshCurrentSession();
        });
    }

    // ============================
    // Sending, editing, regenerating
    // ============================
    function postPrompt(sessionId, text) {
        OpenCode.request("POST", `/api/session/${sessionId}/prompt`, { text: text }, (status, json) => {
            if (status !== 200) return root.setError(status, json);
            root.refreshCurrentSession();
        });
    }

    function sendUserMessage(text) {
        const trimmed = text.trim();
        if (trimmed.length === 0) return;
        if (root.currentSessionId === "") {
            root.newSession(sessionId => root.postPrompt(sessionId, trimmed));
            return;
        }
        root.postPrompt(root.currentSessionId, trimmed);
    }

    // Drops the message and everything after it, then runs onDone.
    function revertFrom(messageId, onDone) {
        const sessionId = root.currentSessionId;
        OpenCode.request("POST", `/api/session/${sessionId}/revert/stage`, { messageID: messageId }, (status, json) => {
            if (status !== 200) return root.setError(status, json);
            OpenCode.request("POST", `/api/session/${sessionId}/revert/commit`, undefined, (commitStatus, commitJson) => {
                if (commitStatus !== 204 && commitStatus !== 200) {
                    OpenCode.request("DELETE", `/api/session/${sessionId}/revert`, undefined, () => {});
                    return root.setError(commitStatus, commitJson);
                }
                root.refreshCurrentSession();
                onDone();
            });
        });
    }

    function editMessage(messageId, text) {
        const trimmed = text.trim();
        if (trimmed.length === 0) return;
        root.revertFrom(messageId, () => root.postPrompt(root.currentSessionId, trimmed));
    }

    function regenerate(assistantMessageId) {
        const index = root.messages.findIndex(message => message.id === assistantMessageId);
        const userMessage = root.messages[index - 1];
        if (index < 1 || userMessage?.role !== "user") return;
        const text = userMessage.text;
        root.revertFrom(userMessage.id, () => root.postPrompt(root.currentSessionId, text));
    }

    function replyPermission(requestId, decision) {
        const path = `/api/session/${root.currentSessionId}/permission/${requestId}/reply`;
        OpenCode.request("POST", path, { decision: decision }, (status, json) => {
            if (status !== 200 && status !== 204) return root.setError(status, json);
            root.refreshPermissions();
        });
    }

    // ============================
    // Prompt from other features
    // ============================
    function openWithPrompt(text) {
        root.pendingPrompt = text;
        GlobalStates.sidebarLeftOpen = true;
        root.promptRequested(text);
    }

    function takePendingPrompt() {
        const text = root.pendingPrompt;
        root.pendingPrompt = "";
        return text;
    }

    // ============================
    // Wiring
    // ============================
    // Starts one refresh per throttle window; a restart would never fire while events keep arriving.
    function scheduleRefresh() {
        if (!refreshTimer.running) refreshTimer.start();
    }

    // Loads models and sessions once the OpenCode server answers.
    function refreshWhenReady() {
        if (!OpenCode.ready) return;
        root.modelRetryTries = 0;
        root.refreshModels();
        root.refreshAll();
    }

    // Restores the saved session after Persistent has loaded states.json.
    function restoreSession() {
        root.currentSessionId = Persistent.states?.ai?.sessionId ?? "";
        if (root.serverReady) root.refreshCurrentSession();
    }

    Component.onCompleted: {
        root.refreshWhenReady();
        if (Persistent.ready) root.restoreSession();
    }

    Connections {
        target: Persistent
        function onReadyChanged() {
            if (Persistent.ready) root.restoreSession();
        }
    }

    Connections {
        target: OpenCode
        function onReadyChanged() {
            root.refreshWhenReady();
        }
        function onEventReceived(event) {
            root.scheduleRefresh();
        }
    }

    Timer {
        id: refreshTimer
        interval: root.refreshThrottle
        onTriggered: root.refreshAll()
    }

    // Retries the model list while OpenCode has not loaded any model yet.
    Timer {
        id: modelRetryTimer
        interval: root.modelRetryInterval
        repeat: true
        running: root.serverReady && root.models.length === 0 && root.modelRetryTries < root.modelRetryMaxTries
        onTriggered: {
            root.modelRetryTries += 1;
            root.refreshModels();
        }
    }
}
