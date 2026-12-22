.pragma library

// Sizes in px and spacing for the AI chat markdown view. Colours live in the QML files (Appearance).
var Style = {
    types: {
        heading: "heading",
        paragraph: "paragraph",
        item: "item",
        quote: "quote",
        table: "table",
        code: "code",
        rule: "rule"
    },
    body: {
        pixelSize: 15,
        lineHeight: 1.5,
        bottomGap: 12
    },
    heading: {
        pixelSize: [22, 19, 16],
        topGap: [20, 18, 14],
        bottomGap: 6,
        lineHeight: 1.25,
        maxLevelIndex: 2
    },
    list: {
        indentPerLevel: 20,
        markerWidth: 20,
        itemGap: 6,
        bottomGap: 12
    },
    quote: {
        barWidth: 3,
        gap: 12,
        bottomGap: 12
    },
    table: {
        cellPadX: 8,
        cellPadY: 6,
        lineWidth: 1,
        bottomGap: 12
    },
    code: {
        pixelSize: 13,
        lineHeight: 1.45,
        padding: 12,
        headerHeight: 24,
        bottomGap: 12
    },
    rule: {
        lineWidth: 1,
        gap: 12
    },
    links: {
        schemes: ["http:", "https:", "mailto:"]
    }
};
