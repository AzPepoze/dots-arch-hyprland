.pragma library

var UNITS = [{ size: 1000000, suffix: "M" }, { size: 1000, suffix: "k" }];

// Token counts: 999 -> "999", 6100 -> "6.1k", 128000 -> "128k", 1048576 -> "1M".
function formatTokens(count) {
    var unit = UNITS.find(item => count >= item.size);
    if (!unit) return `${Math.round(count)}`;
    var text = (count / unit.size).toFixed(1);
    var trimmed = text.endsWith(".0") ? text.slice(0, -2) : text;
    return trimmed + unit.suffix;
}

// Context use: "45.5k / 262.1k (17%)", or "" before any use.
function contextText(used, limit) {
    if (used <= 0) return "";
    if (limit <= 0) return formatTokens(used);
    var percent = Math.round(used / limit * 100);
    return `${formatTokens(used)} / ${formatTokens(limit)} (${percent}%)`;
}
