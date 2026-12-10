pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string source: ""
    property font bodyFont

    readonly property string lineHeight: "115%"
    readonly property var headingScale: ({ h1: 1.25, h2: 1.15, h3: 1.05, h4: 1.05, h5: 1.05, h6: 1.05 })
    readonly property var headingTopMargin: ({ h1: 12, h2: 10, h3: 8, h4: 8, h5: 8, h6: 8 })
    readonly property int headingBottomMargin: 4
    readonly property int paragraphBottomMargin: 8
    readonly property int listIndent: 16
    readonly property int listBottomMargin: 8
    readonly property int itemGap: 2
    readonly property int qtListStep: 40

    // ============================
    // State
    // ============================
    property string html: ""
    property string lastSource: ""
    property bool converting: false

    // ============================
    // Helpers
    // ============================
    function parseStyle(tag) {
        const declared = {};
        const styleAttr = /style="([^"]*)"/g;
        let match;
        while ((match = styleAttr.exec(tag)) !== null) {
            for (const decl of match[1].split(";")) {
                const colon = decl.indexOf(":");
                if (colon > 0) declared[decl.slice(0, colon).trim()] = decl.slice(colon + 1).trim();
            }
        }
        return declared;
    }

    function mergeStyle(tag, overrides) {
        const declared = Object.assign(parseStyle(tag), overrides);
        const style = Object.entries(declared).map(([key, value]) => `${key}:${value}`).join("; ");
        const name = tag.match(/^<\w+/)[0];
        return `${name} style="${style}">`;
    }

    function styleHeading(tagName, tag, inner) {
        const px = Math.round(root.bodyFont.pixelSize * root.headingScale[tagName]);
        const top = root.headingTopMargin[tagName];
        const body = inner
            .replace(/font-size:[^;"]+/g, `font-size:${px}px`)
            .replace(/font-weight:[^;"]+/g, "font-weight:700");
        const style = mergeStyle(tag, {
            "margin-top": `${top}px`,
            "margin-bottom": `${root.headingBottomMargin}px`,
            "line-height": root.lineHeight
        });
        return `${style}${body}</p>`;
    }

    function styleParagraph(tag) {
        return mergeStyle(tag, {
            "margin-top": "0px",
            "margin-bottom": `${root.paragraphBottomMargin}px`,
            "line-height": root.lineHeight
        });
    }

    function styleList(tag) {
        const level = parseInt(parseStyle(tag)["-qt-list-indent"]) || 1;
        const nested = level > 1;
        return mergeStyle(tag, {
            "margin-top": "0px",
            "margin-bottom": nested ? "0px" : `${root.listBottomMargin}px`,
            "margin-left": `${root.listIndent - root.qtListStep}px`,
            "-qt-list-indent": `${level}`
        });
    }

    function styleItem(tag) {
        return mergeStyle(tag, {
            "margin-top": `${root.itemGap}px`,
            "margin-bottom": "0px",
            "line-height": root.lineHeight
        });
    }

    function styleTag(name, tag) {
        if (name === "p") return styleParagraph(tag);
        if (name === "li") return styleItem(tag);
        return styleList(tag);
    }

    function styleHtml(raw) {
        return raw
            .replace(/<(p|ul|ol|li)\b[^>]*>/g, tag => styleTag(tag.match(/^<(\w+)/)[1], tag))
            .replace(/<(h[1-6])([^>]*)>([\s\S]*?)<\/\1>/g, (block, name, attrs, inner) => styleHeading(name, `<p${attrs}>`, inner));
    }

    // ============================
    // Main logic
    // ============================
    TextEdit {
        id: converter
        visible: false
        font: root.bodyFont
        textFormat: TextEdit.MarkdownText
    }

    Timer {
        id: throttle
        interval: 100
        onTriggered: root.convert()
    }

    function convert() {
        if (root.converting || root.source === root.lastSource) return;
        root.converting = true;
        root.lastSource = root.source;
        converter.textFormat = TextEdit.MarkdownText;
        converter.text = root.source;
        converter.textFormat = TextEdit.RichText;
        root.converting = false;
        Qt.callLater(exportHtml);
    }

    function scheduleConvert() {
        if (!throttle.running) throttle.start();
    }

    function exportHtml() {
        root.html = styleHtml(converter.getFormattedText(0, converter.length));
    }

    Component.onCompleted: convert()
    onSourceChanged: scheduleConvert()
    onBodyFontChanged: {
        root.lastSource = "";
        scheduleConvert();
    }
}
