.pragma library

// Token counts: 999 -> "999", 6100 -> "6.1k", 128000 -> "128k".
function formatTokens(count) {
    if (count < 1000) return `${Math.round(count)}`;
    const text = (count / 1000).toFixed(1);
    const trimmed = text.endsWith(".0") ? text.slice(0, -2) : text;
    return `${trimmed}k`;
}
