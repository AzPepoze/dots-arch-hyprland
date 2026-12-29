pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import "ai"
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
    readonly property int deltaFlushInterval: 50
    readonly property int retireDelay: 10000 // longer than a closed sidebar keeps its page (3 s)
    readonly property int modelRetryInterval: 2000
    readonly property int modelRetryMaxTries: 15
    readonly property string agentId: "assistant"
    readonly property string instructionsKey: "desktop"
    readonly property var sessionListEvents: ["session.created", "session.renamed", "session.deleted"]
    readonly property var historyChangeEvents: ["session.compaction.started", "session.compaction.ended", "session.compaction.failed", "session.revert.committed"]
    readonly property var messageEventPrefixes: ["session.step.", "session.text.", "session.reasoning.", "session.tool."]
    readonly property var deltaEventTypes: ({ "session.text.delta": "text", "session.reasoning.delta": "reasoning" })

    // ============================
    // Types
    // ============================
    // Message: AiMessageObject { id, role: user|assistant|notice, text, parts, created, firstToken, completed, tokens, error, attachedText, attachmentCount }
    // Part: AiPartObject { type, text, streaming, created, completed } plus tool fields { id, name, status, input, output, error }
    // Tokens: { input, output, reasoning, cacheRead, cacheWrite }
    // Session: { id, title, updated, busy }
    // Command: { name, description }
    // Model: { ref: { id, providerID }, providerName, name, context, variants: [variant ids] }

    // ============================
    // State
    // ============================
    property var sessions: []
    property string currentSessionId: ""
    property var currentSession: null
    property var messages: []
    property var permissions: []
    property var models: []
    property var commands: []
    property var defaultModelRef: null
    property int modelRetryTries: 0
    property var nextSessionModelRef: null
    property string pendingPrompt: ""
    property string lastError: ""
    property string effort: ""
    property string awaitingUserMessageId: ""
    property var deltaQueue: []
    property var retiredObjects: []
    property var sentInstructions: ({})

    readonly property bool serverReady: OpenCode.ready
    readonly property string serverError: OpenCode.serverError
    readonly property string displayError: root.firstText([root.serverError, root.lastError, AiUndo.errorText, AiUndo.journalError])
    readonly property bool busy: root.isSessionBusy(root.currentSession)
    readonly property var currentModelRef: root.pickCurrentModelRef()
    readonly property var currentModel: root.findModelEntry(root.currentModelRef)
    readonly property var effortLevels: root.currentModel?.variants ?? []
    readonly property real contextLimit: root.currentModel?.context ?? 0
    readonly property var lastFinishedMessage: root.findLastMessage(message => message.role === "assistant" && message.completed > 0)
    readonly property real tokensPerSecond: root.computeTokensPerSecond(root.lastFinishedMessage)
    readonly property var lastTokenMessage: root.findLastMessage(message => message.role === "assistant" && message.tokens.input !== undefined)
    readonly property real contextUsed: root.computeContextUsed(root.lastTokenMessage)

    signal promptRequested(string text)
    signal noticeRequested(string text)
    signal responseFinished()

    onBusyChanged: root.updateAwaiting()

    // ============================
    // Helpers
    // ============================
    function isSessionBusy(session) {
        const time = session?.time ?? {};
        if (time.busy === undefined) return false;
        return time.idle === undefined || time.idle < time.busy;
    }

    function sameItems(first, second) {
        return first.length === second.length && first.every((item, index) => item === second[index]);
    }

    function setIfChanged(target, key, value) {
        if (JSON.stringify(target[key]) === JSON.stringify(value)) return;
        target[key] = value;
    }

    function findMessage(messageId) {
        return root.messages.find(message => message.id === messageId) ?? null;
    }

    function findLastMessage(predicate) {
        for (let index = root.messages.length - 1; index >= 0; index--) {
            const message = root.messages[index];
            if (predicate(message)) return message;
        }
        return null;
    }

    // The user message whose reply has not started, or "" when the session is idle or a reply has started.
    function findAwaitingUserMessageId() {
        if (!root.busy) return "";
        for (let index = root.messages.length - 1; index >= 0; index--) {
            const message = root.messages[index];
            if (message.role === "user") return message.id;
            if (message.parts.length > 0) return "";
        }
        return "";
    }

    function updateAwaiting() {
        root.awaitingUserMessageId = root.findAwaitingUserMessageId();
    }

    // The open session's model, else the model picked for the next session, else the default.
    function pickCurrentModelRef() {
        const sessionModel = root.currentSession?.model;
        if (sessionModel) return sessionModel;
        if (root.nextSessionModelRef) return root.nextSessionModelRef;
        return root.defaultModelRef;
    }

    function isSameModel(first, second) {
        return first?.id === second?.id && first?.providerID === second?.providerID;
    }

    function findModelEntry(modelRef) {
        return root.models.find(model => root.isSameModel(model.ref, modelRef)) ?? null;
    }

    function supportsVariant(modelRef, variant) {
        const entry = root.findModelEntry(modelRef);
        return entry !== null && entry.variants.includes(variant);
    }

    // Adds the chosen effort to a model reference only when that model has the variant.
    function withEffort(modelRef) {
        const body = { id: modelRef.id, providerID: modelRef.providerID };
        if (!root.supportsVariant(modelRef, root.effort)) return body;
        body.variant = root.effort;
        return body;
    }

    function computeTokensPerSecond(message) {
        if (!message || message.firstToken <= 0) return 0;
        const seconds = (message.completed - message.firstToken) / 1000;
        if (seconds <= 0) return 0;
        return (message.tokens.output ?? 0) / seconds;
    }

    function computeContextUsed(message) {
        if (!message) return 0;
        const tokens = message.tokens;
        const fresh = (tokens.input ?? 0) + (tokens.output ?? 0) + (tokens.reasoning ?? 0);
        return fresh + (tokens.cacheRead ?? 0) + (tokens.cacheWrite ?? 0);
    }

    function sessionSummary(session) {
        return {
            id: session.id,
            title: session.title ?? "",
            updated: session.time?.updated ?? 0,
            busy: root.isSessionBusy(session)
        };
    }

    function firstText(texts) {
        return texts.find(text => text.length > 0) ?? "";
    }

    function errorMessage(failed, status, json) {
        if (status === 0) return Translation.tr("%1. OpenCode server is not reachable. It retries by itself; try again shortly.").arg(failed);
        if (status === OpenCode.timeoutStatus) return Translation.tr("%1. OpenCode did not answer in %2 seconds. Try again. If the server is down, it restarts by itself.").arg(failed).arg(OpenCode.requestTimeout / 1000);
        if (status === 200) return Translation.tr("%1. OpenCode sent a reply that could not be read. Try again.").arg(failed);
        const detail = json?.message ?? Translation.tr("no message from OpenCode");
        return Translation.tr("%1. OpenCode returned status %2: %3. Try again.").arg(failed).arg(status).arg(detail);
    }

    function setError(failed, status, json) {
        root.lastError = root.errorMessage(failed, status, json);
    }

    // Destroyed later, so no view still holds a removed object when it goes.
    function retireObjects(objects) {
        root.retiredObjects = root.retiredObjects.concat(objects);
        retireTimer.restart();
    }

    function destroyRetired() {
        for (const object of root.retiredObjects) object.destroy();
        root.retiredObjects = [];
    }

    function retireMessages(messages) {
        for (const message of messages) root.retireObjects([...message.parts, message]);
    }

    function setMessages(next) {
        if (root.sameItems(next, root.messages)) return;
        root.messages = next;
    }

    function clearMessages() {
        root.retireMessages(root.messages);
        root.setMessages([]);
    }

    function dropDeltas() {
        deltaTimer.stop();
        root.deltaQueue = [];
    }

    function clearSelection() {
        root.dropDeltas();
        root.currentSessionId = "";
        root.currentSession = null;
        root.clearMessages();
        root.permissions = [];
        root.updateAwaiting();
        Persistent.states.ai.sessionId = "";
    }

    function closeMissingChat() {
        root.clearSelection();
        root.noticeRequested(Translation.tr("This chat no longer exists, so it was closed."));
    }

    // ============================
    // Message objects (created once, then updated in place)
    // ============================
    Component {
        id: messageFactory
        AiMessageObject {}
    }

    Component {
        id: partFactory
        AiPartObject {}
    }

    function createMessage(snapshot) {
        const message = messageFactory.createObject(root, {});
        root.updateMessage(message, snapshot);
        return message;
    }

    function createPart(snapshot) {
        const part = partFactory.createObject(root, {});
        root.updatePart(part, snapshot);
        return part;
    }

    function updatePart(part, snapshot) {
        const keepStreamedText = part.streaming && (snapshot.text ?? "").length < part.text.length;
        for (const key of Object.keys(snapshot)) {
            if (key === "text" && keepStreamedText) continue;
            root.setIfChanged(part, key, snapshot[key]);
        }
        if (snapshot.completed > 0) root.setIfChanged(part, "streaming", false);
    }

    function updateMessage(message, snapshot) {
        for (const key of Object.keys(snapshot)) {
            if (key !== "parts") root.setIfChanged(message, key, snapshot[key]);
        }
        root.updateParts(message, snapshot.parts);
    }

    // Text and reasoning parts match by kind and order; tool parts match by call id.
    function keyedParts(parts) {
        const counts = {};
        return parts.map(part => {
            const count = counts[part.type] ?? 0;
            counts[part.type] = count + 1;
            const key = part.type === "tool" ? `tool:${part.id}` : `${part.type}:${count}`;
            return { key: key, part: part };
        });
    }

    function mergePart(existing, snapshot) {
        if (!existing) return root.createPart(snapshot);
        root.updatePart(existing, snapshot);
        return existing;
    }

    // Reassigns message.parts only when a part was added, removed or moved.
    function updateParts(message, snapshots) {
        const existingByKey = {};
        for (const entry of root.keyedParts(message.parts)) existingByKey[entry.key] = entry.part;
        const next = root.keyedParts(snapshots).map(entry => root.mergePart(existingByKey[entry.key], entry.part));
        const removed = message.parts.filter(part => !next.includes(part));
        root.retireObjects(removed);
        if (!root.sameItems(next, message.parts)) message.parts = next;
    }

    function ensureAssistantMessage(messageId) {
        const existing = root.findMessage(messageId);
        if (existing) return existing;
        const created = root.createMessage({ id: messageId, role: "assistant", created: Date.now(), parts: [] });
        root.setMessages([...root.messages, created]);
        return created;
    }

    // Ordinal counts the parts of one kind in the message, so streamed and loaded parts line up.
    function ensureAssistantPart(message, kind, ordinal) {
        const parts = message.parts.filter(part => part.type === kind);
        if (parts.length > ordinal) return parts[ordinal];
        const added = [];
        for (let index = parts.length; index <= ordinal; index++) {
            added.push(root.createPart({ type: kind, text: "", streaming: true, created: Date.now(), completed: 0 }));
        }
        message.parts = [...message.parts, ...added];
        return added[added.length - 1];
    }

    function applyDelta(item) {
        const message = root.ensureAssistantMessage(item.messageId);
        const part = root.ensureAssistantPart(message, item.kind, item.ordinal);
        part.streamedText += item.delta;
        // A fetched copy can already hold text whose deltas are still on their way.
        if (part.streamedText.startsWith(part.text)) part.text = part.streamedText;
        part.streaming = true;
    }

    function queueDelta(event, kind) {
        const data = event.data;
        if (data.sessionID !== root.currentSessionId) return;
        root.deltaQueue.push({ messageId: data.assistantMessageID, kind: kind, ordinal: data.ordinal, delta: data.delta });
        if (!deltaTimer.running) deltaTimer.start();
    }

    // Applies every queued delta at once. Runs on the delta timer and on each .ended event.
    function flushDeltas() {
        deltaTimer.stop();
        const queued = root.deltaQueue;
        root.deltaQueue = [];
        if (queued.length === 0) return;
        for (const item of queued) root.applyDelta(item);
        root.updateAwaiting();
    }

    function clearStreaming() {
        for (const message of root.messages) {
            for (const part of message.parts) part.streaming = false;
        }
    }

    // ============================
    // Message normalizing (server JSON to plain snapshots)
    // ============================
    function tokenSnapshot(tokens) {
        if (!tokens) return {};
        return {
            input: tokens.input,
            output: tokens.output,
            reasoning: tokens.reasoning,
            cacheRead: tokens.cache?.read ?? 0,
            cacheWrite: tokens.cache?.write ?? 0
        };
    }

    function toolSnapshot(part) {
        return {
            type: "tool",
            id: part.id,
            name: part.name,
            status: part.state?.status ?? "running",
            input: part.state?.input ?? {},
            output: part.state?.content ?? [],
            error: part.state?.error?.message ?? "",
            calls: (part.state?.metadata?.toolCalls ?? []).map(call => call.tool)
        };
    }

    function textSnapshot(part) {
        return { type: part.type, text: part.text ?? "", created: part.time?.created ?? 0, completed: part.time?.completed ?? 0 };
    }

    function partSnapshot(part) {
        if (part.type === "text" || part.type === "reasoning") return root.textSnapshot(part);
        if (part.type === "tool") return root.toolSnapshot(part);
        return null;
    }

    function userSnapshot(raw) {
        const split = AiAttachments.splitPrompt(raw.text ?? "");
        return {
            id: raw.id,
            role: "user",
            text: split.text,
            attachedText: split.attachedText,
            attachmentCount: split.count + (raw.files ?? []).length,
            created: raw.time?.created ?? 0,
            parts: []
        };
    }

    // An interrupted reply is not an error: the user pressed Stop.
    function errorText(error) {
        if (!error) return "";
        if (error.type === "aborted") return Translation.tr("Stopped");
        return error.message ?? error.type;
    }

    function assistantSnapshot(raw) {
        const parts = (raw.content ?? []).map(part => root.partSnapshot(part)).filter(part => part !== null);
        return {
            id: raw.id,
            role: "assistant",
            created: raw.time?.created ?? 0,
            firstToken: raw.time?.firstToken ?? 0,
            completed: raw.time?.completed ?? 0,
            tokens: root.tokenSnapshot(raw.tokens),
            error: root.errorText(raw.error),
            parts: parts
        };
    }

    function compactionText(raw) {
        if (raw.status === "running") return Translation.tr("Compacting the chat…");
        if (raw.status === "failed") return Translation.tr("Could not compact the chat: %1").arg(root.errorText(raw.error));
        return Translation.tr("Chat compacted");
    }

    function compactionSnapshot(raw) {
        return { id: raw.id, role: "notice", text: root.compactionText(raw), created: raw.time?.created ?? 0, parts: [] };
    }

    function messageSnapshot(raw) {
        if (raw.type === "user") return root.userSnapshot(raw);
        if (raw.type === "assistant") return root.assistantSnapshot(raw);
        if (raw.type === "compaction") return root.compactionSnapshot(raw);
        return null;
    }

    // ============================
    // Refresh (reads from OpenCode, merges by id)
    // ============================
    function refreshSessions() {
        OpenCode.request("GET", `/api/session?limit=${root.sessionListLimit}&order=desc`, undefined, (status, json) => {
            if (status !== 200 || !json?.data) return root.setError(Translation.tr("Could not load your chats"), status, json);
            const list = json.data.map(session => root.sessionSummary(session));
            root.sessions = list.sort((first, second) => second.updated - first.updated);
        });
    }

    function applySession(session) {
        root.currentSession = session;
        root.effort = session.model?.variant ?? "";
        root.syncAgent(session);
    }

    // Moves a chat that was opened with another agent onto this shell's agent.
    function syncAgent(session) {
        if (session.agent === undefined || session.agent === root.agentId) return;
        OpenCode.request("POST", `/api/session/${session.id}/agent`, { agent: root.agentId }, (status, json) => {
            if (status !== 200 && status !== 204) root.setError(Translation.tr("Could not move this chat to the assistant agent"), status, json);
        });
    }

    function refreshCurrentInfo() {
        if (root.currentSessionId === "") return;
        OpenCode.request("GET", `/api/session/${root.currentSessionId}`, undefined, (status, json) => {
            if (status === 404) return root.closeMissingChat();
            if (status !== 200) return root.setError(Translation.tr("Could not load this chat"), status, json);
            root.applySession(json.data);
        });
    }

    function refreshCurrentSession() {
        if (root.currentSessionId === "") return;
        root.refreshCurrentInfo();
        root.refreshMessages();
        root.refreshPermissions();
    }

    function refreshMessages() {
        const sessionId = root.currentSessionId;
        const path = `/api/session/${sessionId}/message?order=desc&limit=${root.messageListLimit}`;
        OpenCode.request("GET", path, undefined, (status, json) => {
            if (status !== 200) return root.setError(Translation.tr("Could not load the messages of this chat"), status, json);
            if (sessionId !== root.currentSessionId) return;
            root.applyMessageList(json.data.reverse());
        });
    }

    function applyMessageList(rawList) {
        const snapshots = rawList.map(raw => root.messageSnapshot(raw)).filter(snapshot => snapshot !== null);
        const next = snapshots.map(snapshot => root.mergeMessage(snapshot));
        root.retireMessages(root.messages.filter(message => !next.includes(message)));
        root.setMessages(next);
        root.updateAwaiting();
    }

    function mergeMessage(snapshot) {
        const existing = root.findMessage(snapshot.id);
        if (!existing) return root.createMessage(snapshot);
        root.updateMessage(existing, snapshot);
        return existing;
    }

    // Fetches one message while a reply runs, so the whole list is not reloaded per event.
    function refreshMessage(sessionId, messageId) {
        OpenCode.request("GET", `/api/session/${sessionId}/message/${messageId}`, undefined, (status, json) => {
            if (status !== 200) return root.setError(Translation.tr("Could not load a reply"), status, json);
            if (sessionId !== root.currentSessionId) return;
            root.applyMessage(json.data);
        });
    }

    function applyMessage(raw) {
        const snapshot = root.messageSnapshot(raw);
        if (!snapshot) return;
        const merged = root.mergeMessage(snapshot);
        if (!root.messages.includes(merged)) root.setMessages([...root.messages, merged]);
        root.updateAwaiting();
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
                if (status !== 200) return root.setError(Translation.tr("Could not load the models"), status, json);
                root.models = json.data.map(model => root.modelEntry(model, names[model.providerID] ?? model.providerID));
            });
        });
        OpenCode.request("GET", "/api/model/default", undefined, (status, json) => {
            if (status === 200 && json.data) root.defaultModelRef = { id: json.data.id, providerID: json.data.providerID };
        });
    }

    // Called again when the command menu opens: the server lists none right after it starts.
    function refreshCommands() {
        OpenCode.request("GET", "/api/command", undefined, (status, json) => {
            if (status === 200) root.commands = json.data;
        });
    }

    function modelEntry(model, providerName) {
        return {
            ref: { id: model.id, providerID: model.providerID },
            providerName: providerName,
            name: model.name,
            context: model.limit?.context ?? 0,
            variants: (model.variants ?? []).map(variant => variant.id)
        };
    }

    // ============================
    // Streaming events
    // ============================
    function isExecutionEnd(type) {
        return type.startsWith("session.execution.") && !type.endsWith(".started");
    }

    // A tool's streamed input arrives as many deltas; its .ended event brings the whole input.
    function isMessageEvent(type) {
        if (type.endsWith(".delta")) return false;
        return root.messageEventPrefixes.some(prefix => type.startsWith(prefix));
    }

    function handleEvent(event) {
        const type = event.type ?? "";
        if (root.deltaEventTypes[type] !== undefined) return root.queueDelta(event, root.deltaEventTypes[type]);
        if (type.endsWith(".ended")) root.flushDeltas();
        if (root.isExecutionEnd(type)) return root.finishExecution(event.data?.sessionID ?? "");
        if (type === "session.execution.started") return root.handleExecutionStart(event);
        if (root.historyChangeEvents.includes(type)) return root.handleHistoryChange(event);
        if (type.startsWith("permission.")) return root.refreshPermissions();
        if (root.sessionListEvents.includes(type)) return root.handleSessionEvent(event);
        if (root.isMessageEvent(type)) return root.refreshEventMessage(event);
    }

    function isCurrentSessionEvent(event) {
        return (event.data?.sessionID ?? "") === root.currentSessionId;
    }

    function handleExecutionStart(event) {
        if (root.isCurrentSessionEvent(event)) root.refreshCurrentInfo();
    }

    function handleHistoryChange(event) {
        if (root.isCurrentSessionEvent(event)) root.scheduleRefresh();
    }

    function handleSessionEvent(event) {
        root.refreshSessions();
        if (root.isCurrentSessionEvent(event)) root.refreshCurrentInfo();
    }

    function refreshEventMessage(event) {
        const data = event.data ?? {};
        const sessionId = data.sessionID ?? "";
        const messageId = data.assistantMessageID ?? data.messageID ?? "";
        if (messageId === "" || sessionId !== root.currentSessionId) return;
        root.refreshMessage(sessionId, messageId);
    }

    function finishExecution(sessionId) {
        if (sessionId !== root.currentSessionId) return root.refreshSessions();
        root.flushDeltas();
        root.clearStreaming();
        root.scheduleRefresh();
        root.responseFinished();
    }

    // Starts one refresh per throttle window; a restart would never fire while events keep arriving.
    function scheduleRefresh() {
        if (!refreshTimer.running) refreshTimer.start();
    }

    // ============================
    // Sessions
    // ============================
    function selectSession(sessionId) {
        root.dropDeltas();
        root.currentSessionId = sessionId;
        root.currentSession = null;
        root.clearMessages();
        root.permissions = [];
        root.lastError = "";
        root.updateAwaiting();
        Persistent.states.ai.sessionId = sessionId;
        root.refreshCurrentSession();
    }

    function newSessionBody() {
        const body = { agent: root.agentId };
        const modelRef = root.nextSessionModelRef ?? (root.effort.length > 0 ? root.defaultModelRef : null);
        if (modelRef) body.model = root.withEffort(modelRef);
        return body;
    }

    function newSession(onCreated) {
        OpenCode.request("POST", "/api/session", root.newSessionBody(), (status, json) => {
            if (status !== 200) return root.setError(Translation.tr("Could not start a new chat"), status, json);
            root.nextSessionModelRef = null;
            root.selectSession(json.data.id);
            root.refreshSessions();
            onCreated?.(json.data.id);
        });
    }

    // Shows an empty chat that keeps the current model and effort; the session is made on the first message.
    function startNewChat() {
        const modelRef = root.currentModelRef;
        const effort = root.effort;
        root.clearSelection();
        root.lastError = "";
        root.nextSessionModelRef = modelRef;
        root.effort = effort;
    }

    function withSession(action) {
        if (root.currentSessionId === "") return root.newSession(action);
        action(root.currentSessionId);
    }

    function compactChat() {
        if (root.currentSessionId === "") return;
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/compact`, {}, (status, json) => {
            if (status !== 200) return root.setError(Translation.tr("Could not compact the chat"), status, json);
            root.lastError = "";
            root.scheduleRefresh();
        });
    }

    // Copies the chat into a new one and opens the copy.
    function forkChat() {
        if (root.currentSessionId === "") return;
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/fork`, {}, (status, json) => {
            if (status !== 200) return root.setError(Translation.tr("Could not copy the chat"), status, json);
            root.lastError = "";
            root.selectSession(json.data.id);
            root.refreshSessions();
        });
    }

    // Removes the last message and its reply, and puts the message back in the input.
    function undoLast() {
        const message = root.findLastMessage(item => item.role === "user");
        if (!message) return root.noticeRequested(Translation.tr("Nothing to undo"));
        if (root.busy) return root.noticeRequested(Translation.tr("Wait for the reply to finish before undoing"));
        const text = message.text;
        root.revertFrom(message.id, () => root.requestPrompt(text));
    }

    function renameSession(sessionId, title) {
        OpenCode.request("PATCH", `/api/session/${sessionId}`, { title: title }, (status, json) => {
            if (status !== 204 && status !== 200) return root.setError(Translation.tr("Could not rename the chat"), status, json);
            root.lastError = "";
            root.refreshSessions();
            if (sessionId === root.currentSessionId) root.refreshCurrentSession();
        });
    }

    function deleteSession(sessionId) {
        OpenCode.request("DELETE", `/api/session/${sessionId}`, undefined, (status, json) => {
            if (status === 404) root.noticeRequested(Translation.tr("This chat was already deleted."));
            else if (status !== 204 && status !== 200) return root.setError(Translation.tr("Could not delete the chat"), status, json);
            else root.lastError = "";
            if (sessionId === root.currentSessionId) root.clearSelection();
            root.refreshSessions();
        });
    }

    function chooseModel(modelRef) {
        root.effort = root.supportsVariant(modelRef, root.effort) ? root.effort : "";
        if (root.currentSessionId === "") {
            root.nextSessionModelRef = modelRef;
            return;
        }
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/model`, { model: root.withEffort(modelRef) }, (status, json) => {
            if (status !== 200 && status !== 204) return root.setError(Translation.tr("Could not change the model"), status, json);
            root.lastError = "";
            root.refreshCurrentSession();
        });
    }

    // Level "" is the model's default; any other level must be one of effortLevels.
    function chooseEffort(level) {
        if (level.length > 0 && !root.effortLevels.includes(level)) return root.noticeRequested(Translation.tr("This model has no such effort level"));
        root.effort = level;
        if (root.currentSessionId === "") return;
        const body = { model: root.withEffort(root.currentModelRef) };
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/model`, body, (status, json) => {
            if (status !== 200 && status !== 204) return root.setError(Translation.tr("Could not change the thinking effort"), status, json);
            root.lastError = "";
            root.refreshCurrentInfo();
        });
    }

    function stop() {
        if (root.currentSessionId === "") return;
        OpenCode.request("POST", `/api/session/${root.currentSessionId}/interrupt`, undefined, (status, json) => {
            if (status !== 200) root.setError(Translation.tr("Could not stop the reply"), status, json);
        });
    }

    // ============================
    // Sending, editing, regenerating
    // ============================
    // Sends the desktop context first when it changed for this session; a failed push still sends the prompt.
    function pushInstructions(sessionId, onDone) {
        const text = AiContext.snapshot();
        if (text.length === 0 || root.sentInstructions[sessionId] === text) return onDone();
        const path = `/api/experimental/session/${sessionId}/instructions/entries/${root.instructionsKey}`;
        OpenCode.request("PUT", path, { value: text }, (status, json) => {
            if (status === 200 || status === 204) root.sentInstructions[sessionId] = text;
            else root.noticeRequested(root.errorMessage(Translation.tr("Could not send the desktop context, so the reply may not include it"), status, json));
            onDone();
        });
    }

    function postPrompt(sessionId, text, files, onSent) {
        root.pushInstructions(sessionId, () => {
            const body = { text: text };
            if (files?.length > 0) body.files = files;
            OpenCode.request("POST", `/api/session/${sessionId}/prompt`, body, (status, json) => {
                if (status !== 200) return root.setError(Translation.tr("Could not send the message"), status, json);
                root.lastError = "";
                root.refreshCurrentSession();
                onSent?.();
            });
        });
    }

    function sendUserMessage(text, onSent) {
        const trimmed = text.trim();
        const attachments = AiAttachments.items;
        if (trimmed.length === 0 && attachments.length === 0) return;
        root.lastError = "";
        const prompt = AiAttachments.buildPrompt(attachments, trimmed);
        const files = AiAttachments.promptFiles(attachments);
        root.withSession(sessionId => root.postPrompt(sessionId, prompt, files, () => {
            AiAttachments.dropSent(attachments);
            onSent?.();
        }));
    }

    function runCommand(name, text) {
        root.lastError = "";
        root.withSession(sessionId => root.pushInstructions(sessionId, () => {
            OpenCode.request("POST", `/api/session/${sessionId}/command`, { name: name, text: text }, (status, json) => {
                if (status !== 204 && status !== 200) return root.setError(Translation.tr("Could not run /%1").arg(name), status, json);
                root.refreshCurrentSession();
            });
        }));
    }

    // Drops the message and everything after it, then runs onDone.
    function revertFrom(messageId, onDone) {
        const sessionId = root.currentSessionId;
        const removeLabel = Translation.tr("Could not remove the last message from the chat");
        OpenCode.request("POST", `/api/session/${sessionId}/revert/stage`, { messageID: messageId }, (status, json) => {
            if (status !== 200) return root.setError(removeLabel, status, json);
            OpenCode.request("POST", `/api/session/${sessionId}/revert/commit`, undefined, (commitStatus, commitJson) => {
                if (commitStatus !== 204 && commitStatus !== 200) {
                    OpenCode.request("DELETE", `/api/session/${sessionId}/revert`, undefined, () => {});
                    return root.setError(removeLabel, commitStatus, commitJson);
                }
                root.lastError = "";
                root.refreshCurrentSession();
                onDone();
            });
        });
    }

    function editMessage(messageId, text) {
        const trimmed = text.trim();
        if (trimmed.length === 0) return;
        const attachedText = root.findMessage(messageId)?.attachedText ?? "";
        root.revertFrom(messageId, () => root.postPrompt(root.currentSessionId, attachedText + trimmed));
    }

    // Runs the user message before this reply again, even when the reply took several steps.
    function regenerate(assistantMessageId) {
        const index = root.messages.findIndex(message => message.id === assistantMessageId);
        const userMessage = root.messages.slice(0, Math.max(index, 0)).reverse().find(message => message.role === "user");
        if (!userMessage) return root.noticeRequested(Translation.tr("Nothing to regenerate: there is no message before this reply"));
        const text = userMessage.attachedText + userMessage.text;
        root.revertFrom(userMessage.id, () => root.postPrompt(root.currentSessionId, text));
    }

    function replyPermission(requestId, decision) {
        const path = `/api/session/${root.currentSessionId}/permission/${requestId}/reply`;
        OpenCode.request("POST", path, { decision: decision }, (status, json) => {
            if (status !== 200 && status !== 204) return root.setError(Translation.tr("Could not answer the permission request"), status, json);
            root.lastError = "";
            root.refreshPermissions();
        });
    }

    // ============================
    // Prompt from other features
    // ============================
    function openWithPrompt(text) {
        GlobalStates.sidebarLeftOpen = true;
        root.requestPrompt(text);
    }

    // Puts text in the input of the chat view that is showing.
    function requestPrompt(text) {
        root.pendingPrompt = text;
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
    // Loads models and sessions once the OpenCode server answers.
    function refreshWhenReady() {
        if (!OpenCode.ready) return;
        root.modelRetryTries = 0;
        root.refreshModels();
        root.refreshCommands();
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
            root.handleEvent(event);
        }
        function onEventsFailed(text) {
            root.lastError = text;
        }
    }

    Binding {
        target: OpenCode
        property: "replying"
        value: root.busy
    }

    Timer {
        id: deltaTimer
        interval: root.deltaFlushInterval
        onTriggered: root.flushDeltas()
    }

    Timer {
        id: retireTimer
        interval: root.retireDelay
        onTriggered: root.destroyRetired()
    }

    Timer {
        id: refreshTimer
        interval: root.refreshThrottle
        onTriggered: root.refreshAll()
    }

    // Retries until the current model is found: the default can be empty right after the server starts.
    Timer {
        id: modelRetryTimer
        interval: root.modelRetryInterval
        repeat: true
        running: root.serverReady && root.currentModel === null && root.modelRetryTries < root.modelRetryMaxTries
        onTriggered: {
            root.modelRetryTries += 1;
            root.refreshModels();
        }
    }
}
