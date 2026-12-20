pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common.functions as CF
import qs.modules.common
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.services.ai

/**
 * Basic service to handle LLM chats. Supports Google's and OpenAI's API formats.
 * Supports Gemini and OpenAI models.
 */
Singleton {
    id: root

    property Component aiMessageComponent: AiMessageData {}
    property Component aiModelComponent: AiModel {}
    property Component geminiApiStrategy: GeminiApiStrategy {}
    property Component openaiApiStrategy: OpenAiApiStrategy {}
    property Component mistralApiStrategy: MistralApiStrategy {}
    property Component aiToolCallComponent: AiToolCallData {}
    property Component toolProcessComponent: Process {
        id: toolProcess
        property var toolCall
        property var toolMessage
        property string output: ""
        stdout: SplitParser {
            onRead: data => { toolProcess.output += data + "\n" }
        }
        onExited: (exitCode, exitStatus) => root.finishToolProcess(toolProcess, exitCode)
    }
    readonly property string interfaceRole: "interface"
    readonly property string apiKeyEnvVarName: "API_KEY"
    readonly property var toolNames: ({
        switchToSearchMode: "switch_to_search_mode",
        getShellConfig: "get_shell_config",
        setShellConfig: "set_shell_config",
        runShellCommand: "run_shell_command",
        calendarEvents: "calendar_events",
        tasksList: "tasks_list",
        calendarAddEvent: "calendar_add_event",
        tasksAdd: "tasks_add",
        tasksComplete: "tasks_complete",
    })

    signal responseFinished()

    property string systemPrompt: {
        let prompt = Config.options?.ai?.systemPrompt ?? "";
        for (let key in root.promptSubstitutions) {
            // prompt = prompt.replaceAll(key, root.promptSubstitutions[key]);
            // QML/JS doesn't support replaceAll, so use split/join
            prompt = prompt.split(key).join(root.promptSubstitutions[key]);
        }
        return prompt;
    }
    // property var messages: []
    property var messageIDs: []
    property var messageByID: ({})
    readonly property var apiKeys: KeyringStorage.keyringData?.apiKeys ?? {}
    readonly property var apiKeysLoaded: KeyringStorage.loaded
    readonly property bool currentModelHasApiKey: {
        const model = models[currentModelId];
        if (!model || !model.requires_key) return true;
        if (!apiKeysLoaded) return false;
        const key = apiKeys[model.key_id];
        return (key?.length > 0);
    }
    property var postResponseHook
    property real temperature: Persistent.states?.ai?.temperature ?? 0.5
    property QtObject tokenCount: QtObject {
        property int input: -1
        property int output: -1
        property int total: -1
    }

    function idForMessage(message) {
        // Generate a unique ID using timestamp and random value
        return Date.now().toString(36) + Math.random().toString(36).substr(2, 8);
    }

    function safeModelName(modelName) {
        return modelName.replace(/:/g, "_").replace(/ /g, "-").replace(/\//g, "-")
    }

    property list<var> defaultPrompts: []
    property list<var> userPrompts: []
    property list<var> promptFiles: [...defaultPrompts, ...userPrompts]
    property list<var> savedChats: []

    property var promptSubstitutions: {
        "{DISTRO}": SystemInfo.distroName,
        // ISO date carries the year: without it models guess a past year for calendar tools.
        "{DATETIME}": `${DateTime.time}, ${DateTime.collapsedCalendarFormat} (${Qt.formatDate(new Date(), "yyyy-MM-dd")})`,
        "{WINDOWCLASS}": ToplevelManager.activeToplevel?.appId ?? "Unknown",
        "{DE}": `${SystemInfo.desktopEnvironment} (${SystemInfo.windowingSystem})` 
    }

    // Each tool is defined once here. ApiStrategy.buildTools converts it to the provider's format.
    readonly property var noArguments: ({ "type": "object", "properties": {} })
    readonly property var functionTools: [
        {
            "name": root.toolNames.getShellConfig,
            "description": "Get the desktop shell config file contents",
            "parameters": root.noArguments,
            "needsApproval": false,
        },
        {
            "name": root.toolNames.setShellConfig,
            "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
            "parameters": {
                "type": "object",
                "properties": {
                    "key": {
                        "type": "string",
                        "description": "The key to set, e.g. `bar.borderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting.",
                    },
                    "value": {
                        "type": "string",
                        "description": "The value to set, e.g. `true`"
                    }
                },
                "required": ["key", "value"]
            },
            "needsApproval": true,
        },
        {
            "name": root.toolNames.runShellCommand,
            "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead.",
            "parameters": {
                "type": "object",
                "properties": {
                    "command": {
                        "type": "string",
                        "description": "The bash command to run",
                    },
                },
                "required": ["command"]
            },
            "needsApproval": true,
        },
        {
            "name": root.toolNames.calendarEvents,
            "description": "List calendar events between two days, inclusive.",
            "parameters": {
                "type": "object",
                "properties": {
                    "from": { "type": "string", "description": "First day, YYYY-MM-DD" },
                    "to": { "type": "string", "description": "Last day, YYYY-MM-DD" }
                },
                "required": ["from", "to"]
            },
            "needsApproval": false,
        },
        {
            "name": root.toolNames.tasksList,
            "description": "List all Google Tasks, with their done state and due day.",
            "parameters": root.noArguments,
            "needsApproval": false,
        },
        {
            "name": root.toolNames.calendarAddEvent,
            "description": "Add an event to the calendar. The user must approve it first.",
            "parameters": {
                "type": "object",
                "properties": {
                    "summary": { "type": "string", "description": "Event title" },
                    "start": { "type": "string", "description": "Start as ISO date-time, e.g. 2030-01-15T09:00:00" },
                    "end": { "type": "string", "description": "End as ISO date-time, after start" }
                },
                "required": ["summary", "start", "end"]
            },
            "needsApproval": true,
        },
        {
            "name": root.toolNames.tasksAdd,
            "description": "Add a Google Task. The user must approve it first.",
            "parameters": {
                "type": "object",
                "properties": {
                    "summary": { "type": "string", "description": "Task title" },
                    "due": { "type": "string", "description": "Optional due day, YYYY-MM-DD" }
                },
                "required": ["summary"]
            },
            "needsApproval": true,
        },
        {
            "name": root.toolNames.tasksComplete,
            "description": "Mark a Google Task as done. Use source_uid and uid from tasks_list. The user must approve it first.",
            "parameters": {
                "type": "object",
                "properties": {
                    "source_uid": { "type": "string", "description": "source_uid of the task" },
                    "uid": { "type": "string", "description": "uid of the task" }
                },
                "required": ["source_uid", "uid"]
            },
            "needsApproval": true,
        },
    ]
    readonly property var switchToSearchTool: ({
        "name": root.toolNames.switchToSearchMode,
        "description": "Search the web",
        "parameters": root.noArguments,
        "needsApproval": false,
    })
    readonly property var googleSearchTool: ({ "name": "google_search", "builtin": "google_search" })

    // Gemini: https://ai.google.dev/gemini-api/docs/function-calling
    // OpenAI: https://platform.openai.com/docs/guides/function-calling
    property string currentTool: Config?.options.ai.tool ?? "search"
    property var tools: ({
        "gemini": {
            "functions": [root.switchToSearchTool, ...root.functionTools],
            "search": [root.googleSearchTool],
            "none": [],
        },
        "openai": {
            "functions": root.functionTools,
            "search": [],
            "none": [],
        },
        "mistral": {
            "functions": root.functionTools,
            "search": [],
            "none": [],
        },
    })

    property list<var> availableTools: Object.keys(root.tools[models[currentModelId]?.api_format])
    property var toolDescriptions: {
        "functions": Translation.tr("Commands, edit configs, search.\nTakes an extra turn to switch to search mode if that's needed"),
        "search": Translation.tr("Gives the model search capabilities (immediately)"),
        "none": Translation.tr("Disable tools")
    }

    // Model properties:
    // - name: Name of the model
    // - icon: Icon name of the model
    // - description: Description of the model
    // - endpoint: Endpoint of the model
    // - model: Model name of the model
    // - requires_key: Whether the model requires an API key
    // - key_id: The identifier of the API key. Use the same identifier for models that can be accessed with the same key.
    // - key_get_link: Link to get an API key
    // - key_get_description: Description of pricing and how to get an API key
    // - api_format: The API format of the model. Can be "openai" or "gemini". Default is "openai".
    // - extraParams: Extra parameters to be passed to the model. This is a JSON object.
    property var models: Config.options.policies.ai === 2 ? {} : {
        "gemini-2.5-flash": aiModelComponent.createObject(this, {
            "name": "Gemini 2.5 Flash",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nNewer model that's slower than its predecessor but should deliver higher quality answers"),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:streamGenerateContent",
            "model": "gemini-2.5-flash",
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: free. Data used for training.\n\n**Instructions**: Log into Google account, allow AI Studio to create Google Cloud project or whatever it asks, go back and click Get API key"),
            "api_format": "gemini",
        }),
        "gemini-3-flash": aiModelComponent.createObject(this, {
            "name": "Gemini 3 Flash",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nPro-level intelligence at the speed and pricing of Flash."),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-3-flash-preview:streamGenerateContent",
            "model": "gemini-3-flash-preview",
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: free. Data used for training.\n\n**Instructions**: Log into Google account, allow AI Studio to create Google Cloud project or whatever it asks, go back and click Get API key"),
            "api_format": "gemini",
        }),
        "mistral-medium-latest": aiModelComponent.createObject(this, {
            "name": "Mistral Medium Latest",
            "icon": "mistral-symbolic",
            "description": Translation.tr("Online | %1's model | Delivers fast, responsive and well-formatted answers. Disadvantages: not very eager to do stuff; might make up unknown function calls").arg("Mistral"),
            "homepage": "https://mistral.ai",
            "endpoint": "https://api.mistral.ai/v1/chat/completions",
            "model": "mistral-medium-latest",
            "requires_key": true,
            "key_id": "mistral",
            "key_get_link": "https://console.mistral.ai/api-keys",
            "key_get_description": Translation.tr("**Instructions**: Log into Mistral account, go to Keys on the sidebar, click Create new key"),
            "api_format": "mistral",
        }),
        "mistral-small-2603": aiModelComponent.createObject(this, {
            "name": "Mistral Small 4",
            "icon": "mistral-symbolic",
            "description": Translation.tr("Online | %1's model | Delivers fast, responsive and well-formatted answers. Disadvantages: not very eager to do stuff; might make up unknown function calls").arg("Mistral"),
            "homepage": "https://mistral.ai",
            "endpoint": "https://api.mistral.ai/v1/chat/completions",
            "model": "mistral-small-2603",
            "requires_key": true,
            "key_id": "mistral",
            "key_get_link": "https://console.mistral.ai/api-keys",
            "key_get_description": Translation.tr("**Instructions**: Log into Mistral account, go to Keys on the sidebar, click Create new key"),
            "api_format": "mistral",
        }),
    }
    property var modelList: Object.keys(root.models)
    property var currentModelId: {
        const saved = Persistent.states?.ai?.model;
        if (saved === "mistral-medium-3") return "mistral-medium-latest";
        if (saved === "mistral-small") return "mistral-small-2603";
        return (saved && models[saved]) ? saved : modelList[0];
    }

    property var apiStrategies: {
        "openai": openaiApiStrategy.createObject(this),
        "gemini": geminiApiStrategy.createObject(this),
        "mistral": mistralApiStrategy.createObject(this),
    }
    property ApiStrategy currentApiStrategy: apiStrategies[models[currentModelId]?.api_format || "openai"]

    function addUserModels() {
        (Config?.options.ai?.extraModels ?? []).forEach(model => {
            const safeModelName = root.safeModelName(model["model"]);
            root.addModel(safeModelName, model)
        });
        root.reloadProviderModels();
    }

    function providerKeyId(providerName) {
        return `provider-${providerName.toLowerCase().replace(/[^a-z0-9]/g, "-")}`;
    }

    function providerModel(provider, modelId) {
        return aiModelComponent.createObject(root, {
            "name": `${provider.name}: ${modelId}`,
            "icon": root.guessModelLogo(modelId),
            "description": Translation.tr("Custom provider | %1").arg(provider.baseUrl),
            "endpoint": `${provider.baseUrl.replace(/\/+$/, "")}/chat/completions`,
            "model": modelId,
            "requires_key": !!root.apiKeys[provider.keyId],
            "key_id": provider.keyId,
            "api_format": "openai",
        });
    }

    property var providerModelKeys: []

    function reloadProviderModels() {
        const kept = {};
        Object.keys(root.models).forEach(key => {
            if (!root.providerModelKeys.includes(key)) kept[key] = root.models[key];
        });
        const providerModels = {};
        (Config?.options.ai?.providers ?? []).forEach(provider => {
            (provider.models ?? []).forEach(modelId => {
                const key = root.safeModelName(`${provider.keyId}-${modelId}`);
                providerModels[key] = root.providerModel(provider, modelId);
            });
        });
        root.providerModelKeys = Object.keys(providerModels);
        root.models = Object.assign(kept, providerModels);
        root.modelList = Object.keys(root.models);
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (!Config.ready) return;
            root.addUserModels()
        }
    }

    Connections {
        target: Config.options.ai
        function onProvidersChanged() { root.reloadProviderModels() }
    }

    Connections {
        target: KeyringStorage
        function onKeyringDataChanged() { root.reloadProviderModels() }
    }

    property string requestScriptFilePath: "/tmp/quickshell/ai/request.sh"
    property string pendingFilePath: ""

    Component.onCompleted: {
        if (Persistent.states?.ai?.model === "mistral-medium-3") {
            Persistent.states.ai.model = "mistral-medium-latest";
        }
        setModel(currentModelId, false, false); // Do necessary setup for model
        root.addUserModels() // Config onReadyChanged above might not fire if config is loaded before this service
    }

    function guessModelLogo(model) {
        const lower = model.toLowerCase();
        if (lower.includes("llama")) return "ollama-symbolic";
        if (lower.includes("gemma")) return "google-gemini-symbolic";
        if (lower.includes("deepseek")) return "deepseek-symbolic";
        if (lower.includes("mistral") || lower.includes("mixtral") || lower.includes("ministral") || lower.includes("codestral")) return "mistral-symbolic";
        if (lower.includes("qwen")) return "spark-symbolic";
        if (/^phi\d*:/i.test(model) || lower.includes("phi")) return "microsoft-symbolic";
        return "spark-symbolic";
    }

    function guessModelName(model) {
        const replaced = model.replace(/-/g, ' ').replace(/:/g, ' ');
        let words = replaced.split(' ');
        words[words.length - 1] = words[words.length - 1].replace(/(\d+)b$/, (_, num) => `${num}B`)
        words = words.map((word) => {
            return (word.charAt(0).toUpperCase() + word.slice(1))
        });
        if (words[words.length - 1] === "Latest") words.pop();
        else words[words.length - 1] = `(${words[words.length - 1]})`; // Surround the last word with square brackets
        const result = words.join(' ');
        return result;
    }

    function addModel(modelName, data) {
        root.models = Object.assign({}, root.models, {
            [modelName]: aiModelComponent.createObject(this, data)
        });
    }

    Process {
        id: getOllamaModels
        running: true
        command: ["bash", "-c", `${Directories.scriptPath}/ai/show-installed-ollama-models.sh`.replace(/file:\/\//, "")]
        stdout: SplitParser {
            onRead: data => {
                try {
                    if (data.length === 0) return;
                    const dataJson = JSON.parse(data);
                    root.modelList = [...root.modelList, ...dataJson];
                    dataJson.forEach(model => {
                        const safeModelName = root.safeModelName(model);
                        root.addModel(safeModelName, {
                            "name": guessModelName(model),
                            "icon": guessModelLogo(model),
                            "description": Translation.tr("Local Ollama model | %1").arg(model),
                            "homepage": `https://ollama.com/library/${model}`,
                            "endpoint": "http://localhost:11434/v1/chat/completions",
                            "model": model,
                            "requires_key": false,
                            "extraParams": {
                                "options": {
                                    "num_ctx": Config?.options?.ai?.ollamaNumCtx ?? 32768
                                }
                            }
                        })
                    });

                    root.modelList = Object.keys(root.models);

                } catch (e) {
                    console.log("Could not fetch Ollama models:", e);
                }
            }
        }
    }

    readonly property string vllmBase: (Config?.options?.ai?.vllmEndpoint ?? "http://localhost:8000").replace(/\/+$/, '')

    Process {
        id: getVllmModels
        running: true
        command: ["bash", "-c", `${Directories.scriptPath}/ai/list-models.sh "${root.vllmBase}/v1"`.replace(/file:\/\//, "")]
        stdout: SplitParser {
            onRead: data => {
                try {
                    if (data.length === 0) return;
                    const dataJson = JSON.parse(data);
                    dataJson.forEach(model => {
                        const safeModelName = root.safeModelName("vllm-" + model);
                        const cleanModel = model.includes('/') ? model.split('/').pop() : model;
                        root.addModel(safeModelName, {
                            "name": `vLLM: ${guessModelName(cleanModel)}`,
                            "icon": guessModelLogo(model),
                            "description": Translation.tr("Local vLLM model | %1").arg(model),
                            "homepage": "https://docs.vllm.ai",
                            "endpoint": `${root.vllmBase}/v1/chat/completions`,
                            "model": model,
                            "requires_key": false,
                        });
                    });

                    root.modelList = Object.keys(root.models);

                } catch (e) {
                    console.log("Could not fetch vLLM models:", e);
                }
            }
        }
    }

    function refreshLocalModels() {
        getOllamaModels.running = false;
        getOllamaModels.running = true;
        getVllmModels.running = false;
        getVllmModels.running = true;
    }

    Process {
        id: getDefaultPrompts
        running: true
        command: ["ls", "-1", Directories.defaultAiPrompts]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                root.defaultPrompts = text.split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${Directories.defaultAiPrompts}/${fileName}`)
            }
        }
    }

    Process {
        id: getUserPrompts
        running: true
        command: ["ls", "-1", Directories.userAiPrompts]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                root.userPrompts = text.split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${Directories.userAiPrompts}/${fileName}`)
            }
        }
    }

    Process {
        id: getSavedChats
        running: true
        command: ["ls", "-1", Directories.aiChats]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                root.savedChats = text.split("\n")
                    .filter(fileName => fileName.endsWith(".json"))
                    .map(fileName => `${Directories.aiChats}/${fileName}`)
            }
        }
    }

    FileView {
        id: promptLoader
        watchChanges: false;
        onLoadedChanged: {
            if (!promptLoader.loaded) return;
            Config.options.ai.systemPrompt = promptLoader.text();
            root.addMessage(Translation.tr("Loaded the following system prompt\n\n---\n\n%1").arg(Config.options.ai.systemPrompt), root.interfaceRole);
        }
    }

    function printPrompt() {
        root.addMessage(Translation.tr("The current system prompt is\n\n---\n\n%1").arg(Config.options.ai.systemPrompt), root.interfaceRole);
    }

    function loadPrompt(filePath) {
        promptLoader.path = "" // Unload
        promptLoader.path = filePath; // Load
        promptLoader.reload();
    }

    function addMessage(message, role, localFilePath = "") {
        if (message.length === 0) return;
        const aiMessage = aiMessageComponent.createObject(root, {
            "role": role,
            "content": message,
            "rawContent": message,
            "localFilePath": localFilePath,
            "thinking": false,
            "done": true,
        });
        const id = idForMessage(aiMessage);
        root.messageIDs = [...root.messageIDs, id];
        root.messageByID[id] = aiMessage;
        return aiMessage;
    }

    function removeMessage(index) {
        if (index < 0 || index >= messageIDs.length) return;
        const id = root.messageIDs[index];
        root.messageIDs.splice(index, 1);
        root.messageIDs = [...root.messageIDs];
        delete root.messageByID[id];
    }

    function addApiKeyAdvice(model) {
        root.addMessage(
            Translation.tr('To set an API key, pass it with the %4 command\n\nTo view the key, pass "get" with the command<br/>\n\n### For %1:\n\n**Link**: %2\n\n%3')
                .arg(model.name).arg(model.key_get_link).arg(model.key_get_description ?? Translation.tr("<i>No further instruction provided</i>")).arg("/key"), 
            Ai.interfaceRole
        );
    }

    function getModel() {
        return models[currentModelId] ?? models[modelList[0]];
    }

    function setModel(modelId, feedback = true, setPersistentState = true) {
        if (!modelId) modelId = ""
        // Find the real model ID case-insensitively.
        const matchedModelId = modelList.find(id => id.toLowerCase() === modelId.toLowerCase())
        if (matchedModelId !== undefined) {
            modelId = matchedModelId
            const model = models[modelId]
            // See if policy prevents online models
            if (Config.options.policies.ai === 2 && !model.endpoint.includes("localhost")) {
                root.addMessage(
                    Translation.tr("Online models disallowed\n\nControlled by `policies.ai` config option"),
                    root.interfaceRole
                );
                return;
            }
            if (setPersistentState) Persistent.states.ai.model = modelId;
            if (feedback) root.addMessage(Translation.tr("Model set to %1").arg(model.name), root.interfaceRole);
            if (model.requires_key) {
                // If key not there show advice
                if (root.apiKeysLoaded && (!root.apiKeys[model.key_id] || root.apiKeys[model.key_id].length === 0)) {
                    root.addApiKeyAdvice(model)
                }
            }
        } else {
            if (feedback) root.addMessage(Translation.tr("Invalid model. Supported: \n```\n") + modelList.join("\n```\n```\n"), Ai.interfaceRole) + "\n```"
        }
    }

    function setTool(tool) {
        if (!root.tools[models[currentModelId]?.api_format] || !(tool in root.tools[models[currentModelId]?.api_format])) {
            root.addMessage(Translation.tr("Invalid tool. Supported tools:\n- %1").arg(root.availableTools.join("\n- ")), root.interfaceRole);
            return false;
        }
        Config.options.ai.tool = tool;
        return true;
    }
    
    function getTemperature() {
        return root.temperature;
    }

    function setTemperature(value) {
        if (value == NaN || value < 0 || value > 2) {
            root.addMessage(Translation.tr("Temperature must be between 0 and 2"), Ai.interfaceRole);
            return;
        }
        Persistent.states.ai.temperature = value;
        root.temperature = value;
        root.addMessage(Translation.tr("Temperature set to %1").arg(value), Ai.interfaceRole);
    }

    function setApiKey(key) {
        const model = models[currentModelId];
        if (!model.requires_key) {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole);
            return;
        }
        if (!key || key.length === 0) {
            const model = models[currentModelId];
            root.addApiKeyAdvice(model)
            return;
        }
        KeyringStorage.setNestedField(["apiKeys", model.key_id], key.trim());
        root.addMessage(Translation.tr("API key set for %1").arg(model.name), Ai.interfaceRole);
    }

    function printApiKey() {
        const model = models[currentModelId];
        if (model.requires_key) {
            const key = root.apiKeys[model.key_id];
            if (key) {
                root.addMessage(Translation.tr("API key:\n\n```txt\n%1\n```").arg(key), Ai.interfaceRole);
            } else {
                root.addMessage(Translation.tr("No API key set for %1").arg(model.name), Ai.interfaceRole);
            }
        } else {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole);
        }
    }

    function printTemperature() {
        root.addMessage(Translation.tr("Temperature: %1").arg(root.temperature), Ai.interfaceRole);
    }

    function clearMessages() {
        root.messageIDs = [];
        root.messageByID = ({});
        root.tokenCount.input = -1;
        root.tokenCount.output = -1;
        root.tokenCount.total = -1;
    }

    FileView {
        id: requesterScriptFile
        onSaved: requester.running = true
        onSaveFailed: root.addMessage(Translation.tr("Could not write the request file, so nothing was sent."), root.interfaceRole)
    }

    Process {
        id: requester
        property list<string> baseCommand: ["bash"]
        property AiMessageData message
        property ApiStrategy currentStrategy

        function markDone() {
            requester.message.done = true;
            if (root.postResponseHook) {
                root.postResponseHook();
                root.postResponseHook = null; // Reset hook after use
            }
            root.saveChat("lastSession")
            root.responseFinished()
        }

        function makeRequest() {
            const model = models[currentModelId];

            // Fetch API keys if needed
            if (model?.requires_key && !KeyringStorage.loaded) KeyringStorage.fetchKeyringData();
            
            requester.currentStrategy = root.currentApiStrategy;
            requester.currentStrategy.reset(); // Reset strategy state

            /* Put API key in environment variable */
            if (model.requires_key) requester.environment[`${root.apiKeyEnvVarName}`] = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : ""

            /* Build endpoint, request data */
            const endpoint = root.currentApiStrategy.buildEndpoint(model);
            const messageArray = root.messageIDs.map(id => root.messageByID[id]);
            const filteredMessageArray = messageArray.filter(message => message.role !== Ai.interfaceRole);
            const data = root.currentApiStrategy.buildRequestData(model, filteredMessageArray, root.systemPrompt, root.temperature, root.tools[model.api_format][root.currentTool], root.pendingFilePath);
            // console.log("[Ai] Request data: ", JSON.stringify(data, null, 2));

            let requestHeaders = {
                "Content-Type": "application/json",
            }
            
            /* Create local message object */
            requester.message = root.aiMessageComponent.createObject(root, {
                "role": "assistant",
                "model": currentModelId,
                "content": "",
                "rawContent": "",
                "thinking": true,
                "done": false,
            });
            const id = idForMessage(requester.message);
            root.messageIDs = [...root.messageIDs, id];
            root.messageByID[id] = requester.message;

            /* Build header string for curl */ 
            let headerString = Object.entries(requestHeaders)
                .filter(([k, v]) => v && v.length > 0)
                .map(([k, v]) => `-H '${k}: ${v}'`)
                .join(' ');

            // console.log("Request headers: ", JSON.stringify(requestHeaders));
            // console.log("Header string: ", headerString);

            /* Get authorization header from strategy */
            const authHeader = requester.currentStrategy.buildAuthorizationHeader(root.apiKeyEnvVarName);
            
            /* Script shebang */
            const scriptShebang = "#!/usr/bin/env bash\n";

            /* Create extra setup when there's an attached file */
            let scriptFileSetupContent = ""
            if (root.pendingFilePath && root.pendingFilePath.length > 0) {
                requester.message.localFilePath = root.pendingFilePath;
                scriptFileSetupContent = requester.currentStrategy.buildScriptFileSetup(root.pendingFilePath);
                root.pendingFilePath = ""
            }

            /* Create command string */
            let scriptRequestContent = ""
            scriptRequestContent += `curl --no-buffer "${endpoint}"`
                + ` ${headerString}`
                + (authHeader ? ` ${authHeader}` : "")
                + ` --data '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(data))}'`
                + "\n"
            
            /* Send the request */
            const scriptContent = requester.currentStrategy.finalizeScriptContent(scriptShebang + scriptFileSetupContent + scriptRequestContent)
            const shellScriptPath = CF.FileUtils.trimFileProtocol(root.requestScriptFilePath)
            requesterScriptFile.path = Qt.resolvedUrl(shellScriptPath)
            requester.command = baseCommand.concat([shellScriptPath]);
            requesterScriptFile.setText(scriptContent)
        }

        stdout: SplitParser {
            onRead: data => {
                if (data.length === 0) return;
                if (requester.message.thinking) requester.message.thinking = false;
                // console.log("[Ai] Raw response line: ", data);

                // Handle response line
                try {
                    const result = requester.currentStrategy.parseResponseLine(data, requester.message);
                    // console.log("[Ai] Parsed response result: ", JSON.stringify(result, null, 2));

                    if (result.functionCall) {
                        requester.message.functionCall = result.functionCall;
                        root.handleFunctionCall(result.functionCall.name, result.functionCall.args, requester.message);
                    }
                    if (result.functionCalls) root.handleToolCalls(result.functionCalls, requester.message);
                    if (result.tokenUsage) {
                        root.tokenCount.input = result.tokenUsage.input;
                        root.tokenCount.output = result.tokenUsage.output;
                        root.tokenCount.total = result.tokenUsage.total;
                    }
                    if (result.finished && requester.message.toolCalls.length === 0) {
                        requester.markDone();
                    }
                    
                } catch (e) {
                    console.log("[AI] Could not parse response: ", e);
                    requester.message.rawContent += data;
                    requester.message.content += data;
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            const result = requester.currentStrategy.onRequestFinished(requester.message);
            if (result.functionCalls) root.handleToolCalls(result.functionCalls, requester.message);

            if (requester.message.toolCalls.length > 0) {
                requester.message.done = true;
                root.continueAfterToolCalls(requester.message);
                return;
            }
            
            if (result.finished) {
                requester.markDone();
            } else if (!requester.message.done) {
                requester.markDone();
            }

            // Handle error responses
            if (requester.message.content.includes("API key not valid")) {
                root.addApiKeyAdvice(models[requester.message.model]);
            }
        }
    }

    function sendUserMessage(message) {
        if (message.length === 0) return;
        const attached = root.pendingFilePath;
        root.addMessage(message, "user", attached);
        requester.makeRequest();
    }

    function attachFile(filePath: string) {
        root.pendingFilePath = CF.FileUtils.trimFileProtocol(filePath);
    }

    function regenerate(messageIndex) {
        if (messageIndex < 0 || messageIndex >= messageIDs.length) return;
        const id = root.messageIDs[messageIndex];
        const message = root.messageByID[id];
        if (message.role !== "assistant") return;
        // Remove all messages after this one
        for (let i = root.messageIDs.length - 1; i >= messageIndex; i--) {
            root.removeMessage(i);
        }
        requester.makeRequest();
    }

    function createFunctionOutputMessage(name, output, includeOutputInChat = true) {
        return aiMessageComponent.createObject(root, {
            "role": "user",
            "content": `[[ Output of ${name} ]]${includeOutputInChat ? ("\n\n<think>\n" + output + "\n</think>") : ""}`,
            "rawContent": `[[ Output of ${name} ]]${includeOutputInChat ? ("\n\n<think>\n" + output + "\n</think>") : ""}`,
            "functionName": name,
            "functionResponse": output,
            "thinking": false,
            "done": true,
            // "visibleToUser": false,
        });
    }

    function addFunctionOutputMessage(name, output) {
        const aiMessage = createFunctionOutputMessage(name, output);
        const id = idForMessage(aiMessage);
        root.messageIDs = [...root.messageIDs, id];
        root.messageByID[id] = aiMessage;
    }

    function rejectCommand(message: AiMessageData) {
        if (!message.functionPending) return;
        message.functionPending = false; // User decided, no more "thinking"
        addFunctionOutputMessage(message.functionName, Translation.tr("Command rejected by user"))
    }

    function approveCommand(message: AiMessageData) {
        if (!message.functionPending) return;
        message.functionPending = false; // User decided, no more "thinking"

        const responseMessage = createFunctionOutputMessage(message.functionName, "", false);
        const id = idForMessage(responseMessage);
        root.messageIDs = [...root.messageIDs, id];
        root.messageByID[id] = responseMessage;

        commandExecutionProc.message = responseMessage;
        commandExecutionProc.baseMessageContent = responseMessage.content;
        commandExecutionProc.shellCommand = message.functionCall.args.command;
        commandExecutionProc.running = true; // Start the command execution
    }

    Process {
        id: commandExecutionProc
        property string shellCommand: ""
        property AiMessageData message
        property string baseMessageContent: ""
        command: ["bash", "-c", shellCommand]
        stdout: SplitParser {
            onRead: (output) => {
                commandExecutionProc.message.functionResponse += output + "\n\n";
                const updatedContent = commandExecutionProc.baseMessageContent + `\n\n<think>\n<tt>${commandExecutionProc.message.functionResponse}</tt>\n</think>`;
                commandExecutionProc.message.rawContent = updatedContent;
                commandExecutionProc.message.content = updatedContent;
            }
        }
        onExited: (exitCode, exitStatus) => {
            commandExecutionProc.message.functionResponse += `[[ Command exited with code ${exitCode} (${exitStatus}) ]]\n`;
            requester.makeRequest(); // Continue
        }
    }

    function handleFunctionCall(name, args: var, message: AiMessageData) {
        if (name === root.toolNames.switchToSearchMode) {
            root.currentTool = "search"
            root.postResponseHook = () => { root.currentTool = "functions" }
            addFunctionOutputMessage(name, Translation.tr("Switched to search mode. Continue with the user's request."))
            requester.makeRequest();
        } else {
            root.handleToolCalls([{ "id": message.functionCall?.id ?? "", "name": name, "args": args ?? {} }], message);
        }
    }

    readonly property var calendarWriteToolNames: [root.toolNames.calendarAddEvent, root.toolNames.tasksAdd, root.toolNames.tasksComplete]
    readonly property var approvalToolNames: root.functionTools.filter(tool => tool.needsApproval).map(tool => tool.name)
    readonly property var calendarToolArgs: ({
        [root.toolNames.calendarEvents]: args => ["events", argText(args.from), argText(args.to)],
        [root.toolNames.tasksList]: args => ["tasks"],
        [root.toolNames.calendarAddEvent]: args => ["add-event", "default", argText(args.summary), argText(args.start), argText(args.end)],
        [root.toolNames.tasksAdd]: args => args.due ? ["add-task", argText(args.summary), argText(args.due)] : ["add-task", argText(args.summary)],
        [root.toolNames.tasksComplete]: args => ["complete-task", argText(args.source_uid), argText(args.uid)],
    })

    function argText(value) {
        return String(value ?? "");
    }

    function hasCalendarTool(name) {
        return Object.prototype.hasOwnProperty.call(root.calendarToolArgs, name);
    }

    function createToolCall(rawCall) {
        const call = root.aiToolCallComponent.createObject(root, {
            "id": rawCall.id,
            "name": rawCall.name,
            "args": rawCall.args,
        });
        if (rawCall.argsError) {
            call.status = "error";
            call.output = Translation.tr("Could not parse the tool arguments as JSON");
        }
        return call;
    }

    function handleToolCalls(rawCalls, message) {
        const calls = rawCalls.map(rawCall => root.createToolCall(rawCall));
        message.toolCalls = [...message.toolCalls, ...calls];
        calls.filter(call => call.status === "running").forEach(call => root.startToolCall(message, call));
    }

    function startToolCall(message, call) {
        if (root.approvalToolNames.includes(call.name)) {
            call.status = "waiting";
            return;
        }
        root.runToolCall(message, call);
    }

    function runToolCall(message, call) {
        if (call.name === root.toolNames.getShellConfig) {
            root.finishToolCall(message, call, true, JSON.stringify(CF.ObjectUtils.toPlainObject(Config.options)));
        } else if (call.name === root.toolNames.setShellConfig) {
            root.runSetShellConfig(message, call);
        } else if (call.name === root.toolNames.runShellCommand) {
            root.runShellCommandTool(message, call);
        } else if (root.hasCalendarTool(call.name)) {
            root.runCalendarTool(message, call);
        } else {
            root.finishToolCall(message, call, false, Translation.tr("Unknown tool: %1").arg(call.name));
        }
    }

    function runSetShellConfig(message, call) {
        if (!call.args.key || !call.args.value) {
            root.finishToolCall(message, call, false, Translation.tr("Invalid arguments. Must provide `key` and `value`."));
            return;
        }
        Config.setNestedValue(call.args.key, call.args.value);
        root.finishToolCall(message, call, true, Translation.tr("Set %1 to %2").arg(call.args.key).arg(call.args.value));
    }

    function runShellCommandTool(message, call) {
        if (!call.args.command || call.args.command.length === 0) {
            root.finishToolCall(message, call, false, Translation.tr("Invalid arguments. Must provide `command`."));
            return;
        }
        root.runProcessTool(message, call, ["bash", "-c", call.args.command]);
    }

    function runCalendarTool(message, call) {
        const buildArgs = root.calendarToolArgs[call.name];
        root.runProcessTool(message, call, CalendarSync.scriptCommand(buildArgs(call.args)));
    }

    function runProcessTool(message, call, command) {
        const proc = root.toolProcessComponent.createObject(root, {
            "command": command,
            "toolCall": call,
            "toolMessage": message,
        });
        proc.running = true;
    }

    function finishToolProcess(proc, exitCode) {
        const ok = exitCode === 0;
        const output = proc.output.trim();
        const shownOutput = ok ? output : `${output}\n[exit code ${exitCode}]`;
        if (ok && root.calendarWriteToolNames.includes(proc.toolCall.name)) CalendarSync.refresh();
        root.finishToolCall(proc.toolMessage, proc.toolCall, ok, shownOutput);
        Qt.callLater(() => proc.destroy());
    }

    function finishToolCall(message, call, ok, output) {
        call.output = output;
        call.status = ok ? "done" : "error";
        root.continueAfterToolCalls(message);
    }

    function continueAfterToolCalls(message) {
        if (!message.done) return; // The reply stream is still open; its exit calls this again
        const pending = message.toolCalls.some(call => call.status === "running" || call.status === "waiting");
        if (pending) return;
        if (!root.usesToolMessages(message)) {
            message.toolCalls.forEach(call => root.addFunctionOutputMessage(call.name, call.output));
        }
        requester.makeRequest();
    }

    function usesToolMessages(message) {
        return (models[message.model]?.api_format ?? "openai") === "openai";
    }

    function approveToolCall(message, call) {
        if (call.status !== "waiting") return;
        call.status = "running";
        root.runToolCall(message, call);
    }

    function rejectToolCall(message, call) {
        if (call.status !== "waiting") return;
        root.finishToolCall(message, call, false, Translation.tr("User rejected this call"));
    }

    function chatToJson() {
        return root.messageIDs.map(id => {
            const message = root.messageByID[id]
            return ({
                "role": message.role,
                "rawContent": message.rawContent,
                "fileMimeType": message.fileMimeType,
                "fileUri": message.fileUri,
                "localFilePath": message.localFilePath,
                "model": message.model,
                "thinking": false,
                "done": true,
                "annotations": message.annotations,
                "annotationSources": message.annotationSources,
                "functionName": message.functionName,
                "functionCall": message.functionCall,
                "functionResponse": message.functionResponse,
                "visibleToUser": message.visibleToUser,
                "toolCalls": message.toolCalls.map(call => ({
                    "id": call.id,
                    "name": call.name,
                    "args": call.args,
                    "status": call.status,
                    "output": call.output,
                })),
            })
        })
    }

    FileView {
        id: chatSaveFile
        property string chatName: ""
        path: chatName.length > 0 ? `${Directories.aiChats}/${chatName}.json` : ""
        blockLoading: true // Prevent race conditions
    }

    /**
     * Saves chat to a JSON list of message objects.
     * @param chatName name of the chat
     */
    function saveChat(chatName) {
        chatSaveFile.chatName = chatName.trim()
        const saveContent = JSON.stringify(root.chatToJson())
        chatSaveFile.setText(saveContent)
        getSavedChats.running = true;
    }

    // A "running" call has no process left after a restart, so it is marked as interrupted.
    function restoredToolCallProps(call) {
        if (call.status !== "running") return call
        return Object.assign({}, call, { status: "error", output: Translation.tr("Interrupted") })
    }

    /**
     * Loads chat from a JSON list of message objects.
     * @param chatName name of the chat
     */
    function loadChat(chatName) {
        try {
            chatSaveFile.chatName = chatName.trim()
            chatSaveFile.reload()
            const saveContent = chatSaveFile.text()
            // console.log(saveContent)
            const saveData = JSON.parse(saveContent)
            root.clearMessages()
            for (let i = 0; i < saveData.length; i++) {
                const message = saveData[i];
                root.messageByID[i] = root.aiMessageComponent.createObject(root, {
                    "role": message.role,
                    "rawContent": message.rawContent,
                    "content": message.rawContent,
                    "fileMimeType": message.fileMimeType,
                    "fileUri": message.fileUri,
                    "localFilePath": message.localFilePath,
                    "model": message.model,
                    "thinking": message.thinking,
                    "done": message.done,
                    "annotations": message.annotations,
                    "annotationSources": message.annotationSources,
                    "functionName": message.functionName,
                    "functionCall": message.functionCall,
                    "functionResponse": message.functionResponse,
                    "visibleToUser": message.visibleToUser,
                    "toolCalls": (message.toolCalls ?? []).map(call => root.aiToolCallComponent.createObject(root, root.restoredToolCallProps(call))),
                });
            }
            root.messageIDs = saveData.map((_, i) => i);
        } catch (e) {
            console.log("[AI] Could not load chat: ", e);
        } finally {
            getSavedChats.running = true;
        }
    }
}
