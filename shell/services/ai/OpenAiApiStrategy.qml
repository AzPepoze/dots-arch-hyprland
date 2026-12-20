import QtQuick
import qs.modules.common
import qs.modules.common.functions as CF

ApiStrategy {
    property bool isReasoning: false
    property var pendingToolCalls: ({})
    readonly property string localImagePrefix: "__LOCAL_IMAGE_FILE__:"
    
    function buildEndpoint(model: AiModel): string {
        // console.log("[AI] Endpoint: " + model.endpoint);
        return model.endpoint;
    }

    function buildRequestData(model: AiModel, messages, systemPrompt: string, temperature: real, tools: list<var>, filePath: string) {
        const hasPendingFile = (filePath && filePath.length > 0);

        let formattedMessages = [
            { role: "system", content: systemPrompt }
        ];

        for (let i = 0; i < messages.length; i++) {
            const message = messages[i];
            const content = message.role === "assistant" ? stripThinkBlocks(message.rawContent ?? "") : message.rawContent;
            const toolCalls = message.toolCalls ?? [];
            if (message.role === "assistant" && toolCalls.length > 0) {
                formattedMessages.push(buildAssistantToolCallMessage(content, toolCalls));
                toolCalls.forEach(call => formattedMessages.push(buildToolResultMessage(call)));
                continue;
            }
            if (message.role === "assistant" && content.length === 0) continue;
            const isLastMessage = (i === messages.length - 1);

            let imagePath = "";
            if (isLastMessage && hasPendingFile) {
                imagePath = CF.FileUtils.trimFileProtocol(filePath);
            } else if (message.localFilePath && message.localFilePath.length > 0) {
                imagePath = CF.FileUtils.trimFileProtocol(message.localFilePath);
            }

            if (imagePath.length > 0 && message.role === "user") {
                formattedMessages.push({
                    "role": message.role,
                    "content": [
                        {
                            "type": "text",
                            "text": content
                        },
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": `${localImagePrefix}${imagePath}`
                            }
                        }
                    ]
                });
            } else {
                formattedMessages.push({
                    "role": message.role,
                    "content": content
                });
            }
        }

        let baseData = {
            "model": model.model,
            "messages": formattedMessages,
            "stream": true,
            "tools": buildTools(tools),
            "temperature": temperature,
        };
        return model.extraParams ? Object.assign({}, baseData, model.extraParams) : baseData;
    }

    function buildAssistantToolCallMessage(content: string, toolCalls) {
        return {
            "role": "assistant",
            "content": content,
            "tool_calls": toolCalls.map(call => ({
                "id": call.id,
                "type": "function",
                "function": {
                    "name": call.name,
                    "arguments": JSON.stringify(call.args)
                }
            }))
        };
    }

    function buildToolResultMessage(call) {
        return {
            "role": "tool",
            "tool_call_id": call.id,
            "content": call.output
        };
    }

    function accumulateToolCallDelta(delta) {
        const index = delta.index ?? 0;
        const pending = pendingToolCalls[index] ?? { "id": "", "name": "", "arguments": "" };
        if (delta.id) pending.id = delta.id;
        if (delta.function?.name) pending.name = delta.function.name;
        pending.arguments += delta.function?.arguments ?? "";
        pendingToolCalls[index] = pending;
    }

    function parseToolArguments(text: string): var {
        if (text.trim().length === 0) return { "args": {}, "argsError": false };
        try {
            return { "args": JSON.parse(text), "argsError": false };
        } catch (e) {
            return { "args": {}, "argsError": true };
        }
    }

    function toFunctionCall(pending): var {
        const parsed = parseToolArguments(pending.arguments);
        return { "id": pending.id, "name": pending.name, "args": parsed.args, "argsError": parsed.argsError };
    }

    function takePendingToolCalls(): var {
        const calls = Object.keys(pendingToolCalls).map(key => toFunctionCall(pendingToolCalls[key]));
        pendingToolCalls = {};
        return calls;
    }

    function stripThinkBlocks(text: string): string {
        return text.replace(/<think>[\s\S]*?(<\/think>|$)/g, "").trim();
    }

    function buildAuthorizationHeader(apiKeyEnvVarName: string): string {
        return `-H "Authorization: Bearer \$\{${apiKeyEnvVarName}\}"`;
    }

    function buildScriptFileSetup(filePath) {
        return "mkdir -p /tmp/quickshell/ai\n";
    }

    function finalizeScriptContent(scriptContent: string): string {
        if (!scriptContent.includes(localImagePrefix)) {
            return scriptContent;
        }

        const dataMarker = " --data '";
        const markerIndex = scriptContent.lastIndexOf(dataMarker);
        if (markerIndex === -1) return scriptContent;

        const beforeData = scriptContent.substring(0, markerIndex);
        let afterData = scriptContent.substring(markerIndex + dataMarker.length);
        if (afterData.endsWith("\n")) afterData = afterData.slice(0, -1);
        if (afterData.endsWith("'")) afterData = afterData.slice(0, -1);

        const jsonPayload = afterData.replace(/'\\''/g, "'");

        const curlCmdIndex = beforeData.lastIndexOf("curl ");
        const prefixBeforeCurl = beforeData.substring(0, curlCmdIndex);
        const curlCmd = beforeData.substring(curlCmdIndex);

        const pythonScriptPath = `${CF.FileUtils.trimFileProtocol(Directories.scriptPath)}/ai/prepare-openai-payload.py`;

        let res = "";
        res += prefixBeforeCurl;
        res += `cat << 'QUICKSHELL_AI_PAYLOAD_EOF' > /tmp/quickshell/ai/payload_template.json\n`;
        res += `${jsonPayload}\n`;
        res += `QUICKSHELL_AI_PAYLOAD_EOF\n\n`;
        res += `python3 '${pythonScriptPath}' /tmp/quickshell/ai/payload_template.json /tmp/quickshell/ai/payload.json\n\n`;
        res += `${curlCmd} --data-binary "@/tmp/quickshell/ai/payload.json"\n`;
        return res;
    }

    function parseResponseLine(line, message) {
        // Remove 'data: ' prefix if present and trim whitespace
        let cleanData = line.trim();
        if (cleanData.startsWith("data:")) {
            cleanData = cleanData.slice(5).trim();
        }

        // console.log("[AI] OpenAI: Data:", cleanData);
        
        // Handle special cases
        if (!cleanData || cleanData.startsWith(":")) return {};
        if (cleanData === "[DONE]") {
            return { finished: true };
        }
        
        // Real stuff
        try {
            const dataJson = JSON.parse(cleanData);

            // Error response handling
            if (dataJson.error) {
                const errorMsg = `**Error**: ${dataJson.error.message || JSON.stringify(dataJson.error)}`;
                message.rawContent += errorMsg;
                message.content += errorMsg;
                return { finished: true };
            }

            appendTextDelta(dataJson, message);
            const choice = dataJson.choices?.[0];
            if (choice?.delta?.tool_calls) {
                choice.delta.tool_calls.forEach(delta => accumulateToolCallDelta(delta));
            }

            const result = {};
            if (choice?.finish_reason === "tool_calls") {
                result.functionCalls = takePendingToolCalls();
            }

            // Usage metadata
            if (dataJson.usage) {
                result.tokenUsage = {
                    input: dataJson.usage.prompt_tokens ?? -1,
                    output: dataJson.usage.completion_tokens ?? -1,
                    total: dataJson.usage.total_tokens ?? -1
                };
            }

            if (dataJson.done) result.finished = true;
            return result;
            
        } catch (e) {
            console.log("[AI] OpenAI: Could not parse line: ", e);
            message.rawContent += line;
            message.content += line;
        }
        
        return {};
    }

    function appendTextDelta(dataJson, message) {
        const delta = dataJson.choices?.[0]?.delta;
        const responseContent = delta?.content || dataJson.message?.content;
        const responseReasoning = delta?.reasoning || delta?.reasoning_content;

        let newContent = "";
        if (responseContent && responseContent.length > 0) {
            if (isReasoning) {
                isReasoning = false;
                const endBlock = "\n\n</think>\n\n";
                message.content += endBlock;
                message.rawContent += endBlock;
            }
            newContent = responseContent;
        } else if (responseReasoning && responseReasoning.length > 0) {
            if (!isReasoning) {
                isReasoning = true;
                const startBlock = "\n\n<think>\n\n";
                message.rawContent += startBlock;
                message.content += startBlock;
            }
            newContent = responseReasoning;
        }

        message.content += newContent;
        message.rawContent += newContent;
    }
    
    function onRequestFinished(message) {
        if (Object.keys(pendingToolCalls).length === 0) return {};
        return { "functionCalls": takePendingToolCalls() };
    }
    
    function reset() {
        isReasoning = false;
        pendingToolCalls = {};
    }

}
