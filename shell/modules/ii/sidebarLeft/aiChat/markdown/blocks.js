.pragma library

.import "constants.js" as Constants

var Types = Constants.Style.types;

// ============================
// Patterns
// ============================

var HEADING_LINE = /^\s{0,3}(#{1,6})(?:\s+(.*?))?\s*$/;
var RULE_LINE = /^\s{0,3}([-*_])(?:\s*\1){2,}\s*$/;
var QUOTE_LINE = /^\s{0,3}>\s?(.*)$/;
var ITEM_LINE = /^(\s*)([-*+]|\d+[.)])\s+(.*)$/;
var CHECKBOX = /^\[([ xX])\]\s+(.*)$/;
var FENCE_OPEN = /^\s{0,3}(`{3,}|~{3,})\s*([^\s`]*)/;
var INDENTED_TEXT = /^\s{2,}\S/;
var SEPARATOR_CELL = /^:?-+:?$/;
var LEADING_MARKER = /^(\s*)([#>*+\-]|\d+[.)])(?=\s|$)/gm;
var CODE_OR_UNDERSCORES = /(`+[^`]*`+)|(^|[\s(\["'*])(_{1,2})(?=[^\s_])([^_\n]*[^\s_])\3(?!\w)/g;

// ============================
// Lines
// ============================

function lineAt(src, pos) {
    var newline = src.indexOf("\n", pos);
    var terminated = newline !== -1;
    var lineEnd = terminated ? newline : src.length;
    var next = terminated ? newline + 1 : src.length;
    return { text: src.slice(pos, lineEnd), terminated: terminated, next: next };
}

function isBlank(text) {
    return text.trim().length === 0;
}

function closesFence(text, marker) {
    var trimmed = text.trim();
    var fenceChar = marker.charAt(0);
    return trimmed.length >= marker.length && trimmed === fenceChar.repeat(trimmed.length);
}

// ============================
// Cells
// ============================

function splitCells(text) {
    var trimmed = text.trim();
    if (trimmed.charAt(0) === "|") trimmed = trimmed.slice(1);
    if (trimmed.charAt(trimmed.length - 1) === "|") trimmed = trimmed.slice(0, -1);
    return trimmed.split("|").map(cell => cell.trim());
}

function isSeparatorRow(text) {
    var cells = splitCells(text);
    return cells.length > 0 && cells.every(cell => SEPARATOR_CELL.test(cell));
}

function alignOf(cell) {
    var left = cell.charAt(0) === ":";
    var right = cell.charAt(cell.length - 1) === ":";
    if (left && right) return "center";
    if (right) return "right";
    return "left";
}

// ============================
// Block parsers
// Each returns { type, ..., end } or null. `end` is the offset after the block's last line.
// ============================

function parseFence(src, pos) {
    var open = lineAt(src, pos);
    var match = FENCE_OPEN.exec(open.text);
    if (!match) return null;
    var marker = match[1];
    var body = [];
    var cursor = open.next;
    var closed = false;
    while (cursor < src.length && !closed) {
        var line = lineAt(src, cursor);
        closed = closesFence(line.text, marker);
        if (!closed) body.push(line.text);
        cursor = line.next;
    }
    return { type: Types.code, lang: match[2], text: body.join("\n"), closed: closed, end: cursor };
}

function parseHeading(src, pos) {
    var line = lineAt(src, pos);
    var match = HEADING_LINE.exec(line.text);
    if (!match) return null;
    return { type: Types.heading, level: match[1].length, text: match[2] || "", end: line.next };
}

function parseRule(src, pos) {
    var line = lineAt(src, pos);
    if (!RULE_LINE.test(line.text)) return null;
    return { type: Types.rule, end: line.next };
}

function parseQuote(src, pos) {
    var parts = [];
    var cursor = pos;
    var match = QUOTE_LINE.exec(lineAt(src, cursor).text);
    while (match) {
        var line = lineAt(src, cursor);
        parts.push(match[1]);
        cursor = line.next;
        match = cursor < src.length ? QUOTE_LINE.exec(lineAt(src, cursor).text) : null;
    }
    if (parts.length === 0) return null;
    return { type: Types.quote, text: parts.join("\n"), end: cursor };
}

function markerText(raw) {
    if (/^\d/.test(raw)) return raw.replace(")", ".");
    return "•";
}

function takeCheckbox(item, text) {
    var box = CHECKBOX.exec(text);
    if (!box) return text;
    item.checked = box[1] !== " ";
    return box[2];
}

function parseItem(src, pos) {
    var line = lineAt(src, pos);
    var match = ITEM_LINE.exec(line.text);
    if (!match) return null;
    var item = {
        type: Types.item,
        depth: Math.floor(match[1].length / 2),
        marker: markerText(match[2]),
        checked: null,
        text: ""
    };
    var parts = [takeCheckbox(item, match[3])];
    var cursor = line.next;
    while (cursor < src.length && isItemContinuation(src, cursor)) {
        var next = lineAt(src, cursor);
        parts.push(next.text.trim());
        cursor = next.next;
    }
    item.text = parts.join("\n");
    item.end = cursor;
    return item;
}

function isItemContinuation(src, pos) {
    var text = lineAt(src, pos).text;
    if (!INDENTED_TEXT.test(text)) return false;
    return parseSpecialBlock(src, pos) === null;
}

function parseTable(src, pos) {
    var header = lineAt(src, pos);
    if (header.text.indexOf("|") === -1) return null;
    var separator = lineAt(src, header.next);
    if (!separator.terminated || !isSeparatorRow(separator.text)) return null;
    var rows = [];
    var cursor = separator.next;
    while (cursor < src.length) {
        var row = lineAt(src, cursor);
        if (row.text.indexOf("|") === -1 || isBlank(row.text)) break;
        rows.push(splitCells(row.text));
        cursor = row.next;
    }
    return {
        type: Types.table,
        header: splitCells(header.text),
        align: splitCells(separator.text).map(alignOf),
        rows: rows,
        end: cursor
    };
}

function parseSpecialBlock(src, pos) {
    return parseFence(src, pos)
        || parseHeading(src, pos)
        || parseRule(src, pos)
        || parseQuote(src, pos)
        || parseItem(src, pos)
        || parseTable(src, pos)
        || null;
}

function parseParagraph(src, pos) {
    var lines = [];
    var cursor = pos;
    while (cursor < src.length) {
        var line = lineAt(src, cursor);
        if (isBlank(line.text)) break;
        if (lines.length > 0 && parseSpecialBlock(src, cursor) !== null) break;
        lines.push(line.text);
        cursor = line.next;
    }
    return { type: Types.paragraph, text: lines.join("\n"), end: cursor };
}

// ============================
// Region parsing
// ============================

function parseBlocks(src) {
    var blocks = [];
    var cursor = 0;
    while (cursor < src.length) {
        var line = lineAt(src, cursor);
        if (isBlank(line.text)) {
            cursor = line.next;
            continue;
        }
        var block = parseSpecialBlock(src, cursor) || parseParagraph(src, cursor);
        blocks.push(block);
        cursor = block.end;
    }
    return blocks;
}

// ============================
// Incremental state
// ============================

function createParser() {
    return { source: "", finished: [], resume: 0 };
}

function resetParser(parser) {
    parser.source = "";
    parser.finished = [];
    parser.resume = 0;
}

function withoutEnd(block) {
    delete block.end;
    return block;
}

function finishBlock(parser, block, nextType) {
    block.key = parser.finished.length;
    block.nextType = nextType;
    parser.finished.push(withoutEnd(block));
}

// Finished blocks keep their objects; only the last block is parsed again on each call.
function update(parser, text) {
    if (text.indexOf(parser.source) !== 0) resetParser(parser);
    var regionStart = parser.resume;
    var blocks = parseBlocks(text.slice(regionStart));
    var consumed = 0;
    for (var i = 0; i < blocks.length - 1; i++) {
        consumed = blocks[i].end;
        finishBlock(parser, blocks[i], blocks[i + 1].type);
    }
    parser.resume = regionStart + consumed;
    parser.source = text;
    var result = parser.finished.slice();
    if (blocks.length > 0) {
        var tail = withoutEnd(blocks[blocks.length - 1]);
        tail.key = parser.finished.length;
        tail.nextType = "";
        result.push(tail);
    }
    return result;
}

// ============================
// Inline helpers
// ============================

function escapeMarker(marker) {
    if (/\d/.test(marker)) return marker.slice(0, -1) + "\\" + marker.slice(-1);
    return "\\" + marker;
}

function escapeMarkers(text) {
    return text.replace(LEADING_MARKER, (match, indent, marker) => indent + escapeMarker(marker));
}

// Qt draws _text_ as underlined, so emphasis is written with asterisks. Code spans stay as they are.
function underscoresToAsterisks(text) {
    return text.replace(CODE_OR_UNDERSCORES, (match, code, before, marker, inner) => {
        if (code) return code;
        var asterisks = "*".repeat(marker.length);
        return before + asterisks + inner + asterisks;
    });
}

function inlineMarkdown(text) {
    return underscoresToAsterisks(escapeMarkers(text));
}

function isSafeLink(url) {
    var lower = url.toLowerCase();
    return Constants.Style.links.schemes.some(scheme => lower.indexOf(scheme) === 0);
}
