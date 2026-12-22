.pragma library

// One reply is several server messages, so consecutive assistant messages form one turn (one list row).
function buildTurns(messages) {
    const turns = [];
    for (const message of messages) {
        const last = turns[turns.length - 1];
        if (message.role === "assistant" && last?.role === "assistant") {
            last.messages.push(message);
        } else {
            turns.push({ id: message.id, role: message.role, messages: [message] });
        }
    }
    return turns;
}

// Array.prototype.flatMap is not available for these message arrays in the QML engine.
function turnParts(messages) {
    const parts = [];
    for (const message of messages) parts.push(...message.parts);
    return parts;
}

function isEmptyText(part) {
    // Checks streaming first: a streaming text is not read, so the segments do not rebuild on every token.
    return part.type === "text" && !part.streaming && part.text.length === 0;
}

function isActivityPart(part) {
    return part.type === "reasoning" || part.type === "tool";
}

function segmentType(part) {
    return part.type === "text" ? "text" : "activity";
}

function groupSegments(parts) {
    const segments = [];
    for (const part of parts) {
        if (isEmptyText(part) || !(part.type === "text" || isActivityPart(part))) continue;
        const type = segmentType(part);
        const last = segments[segments.length - 1];
        if (type === "activity" && last?.type === "activity") {
            last.parts.push(part);
        } else {
            segments.push({ type: type, parts: [part] });
        }
    }
    return segments;
}

function buildSegments(parts) {
    return groupSegments(parts).map((segment, index) => ({
        key: `${index}:${segment.type}`,
        type: segment.type,
        parts: segment.parts
    }));
}

// A tool part can run several tools (for example code that calls them), so it lists each one.
function toolNames(part) {
    return part.calls.length > 0 ? part.calls : [part.name];
}

function countTools(parts) {
    const counts = new Map();
    for (const part of parts) {
        if (part.type !== "tool") continue;
        for (const name of toolNames(part)) counts.set(name, (counts.get(name) ?? 0) + 1);
    }
    return [...counts].map(([name, count]) => ({ name: name, count: count }));
}
