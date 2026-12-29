pragma Singleton
pragma ComponentBehavior: Bound

import qs.services
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * Clipboard or selected text the user attached to the next AI message.
 * Read only when attach() is called, never by itself.
 */
Singleton {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int maxTextLength: 20000
    readonly property string sourceClipboard: "clipboard"
    readonly property string sourceSelection: "selection"
    readonly property string imagePrefix: "image:"
    readonly property string textPrefix: "text:"
    readonly property var attachedBlocks: /^(?:<attached source="[a-z]+">\n[\s\S]*?\n<\/attached>\n\n)+/
    readonly property string errorPrefix: "error:"
    readonly property string noClipboardTool: "no-wl-paste"
    readonly property string readScript: `
        umask 077
        flag=()
        [ "$1" = selection ] && flag=(--primary)
        command -v wl-paste >/dev/null || { printf 'error:no-wl-paste'; exit 0; }
        if wl-paste "\${flag[@]}" --list-types 2>/dev/null | grep -qx image/png; then
            dir="$XDG_RUNTIME_DIR/quickshell-ai"
            file="$dir/attach-$(date +%s%N).png"
            mkdir -p "$dir" && wl-paste "\${flag[@]}" --type image/png > "$file" && printf 'image:%s' "$file" || printf 'error:image-write'
        else
            printf 'text:'
            wl-paste "\${flag[@]}" --no-newline 2>/dev/null | head -c "$(( $2 + 1 ))"
        fi`

    // ============================
    // Types
    // ============================
    // Attachment: { source, kind: "text" | "image", text, path }

    // ============================
    // State
    // ============================
    property var items: []
    property string readingSource: ""

    signal noticeRequested(string text)

    // ============================
    // Attaching
    // ============================
    function attach(source) {
        if (reader.running) return root.noticeRequested(Translation.tr("Still reading the clipboard, try again in a moment."));
        root.readingSource = source;
        reader.command = ["bash", "-c", root.readScript, "attach", source, String(root.maxTextLength)];
        reader.running = true;
    }

    function add(item) {
        root.items = [...root.items, item];
    }

    function readResult(output) {
        const source = root.readingSource;
        if (output.startsWith(root.imagePrefix)) {
            root.add({ source: source, kind: "image", text: "", path: output.slice(root.imagePrefix.length) });
            return;
        }
        if (output.startsWith(root.errorPrefix)) return root.failAttach(output.slice(root.errorPrefix.length));
        root.addText(source, output.slice(root.textPrefix.length));
    }

    function emptyText(source) {
        if (source === root.sourceSelection) return Translation.tr("Nothing to attach: no text is selected.");
        return Translation.tr("Nothing to attach: the clipboard is empty.");
    }

    function addText(source, raw) {
        if (raw.trim().length === 0) return root.noticeRequested(root.emptyText(source));
        if (raw.length > root.maxTextLength) root.noticeRequested(Translation.tr("The text was cut to the first %1 characters.").arg(root.maxTextLength));
        root.add({ source: source, kind: "text", text: raw.slice(0, root.maxTextLength), path: "" });
    }

    function failAttach(code) {
        if (code === root.noClipboardTool) return root.noticeRequested(Translation.tr("Cannot read the clipboard: wl-paste is not installed. Install wl-clipboard, then try again."));
        const message = Translation.tr("Could not save the clipboard image. Check that the runtime folder is writable, then try again.");
        const detail = readError.text.trim();
        if (detail.length === 0) return root.noticeRequested(message);
        root.noticeRequested(Translation.tr("%1 Detail: %2").arg(message).arg(detail));
    }

    function remove(index) {
        const removed = root.items[index];
        root.items = root.items.filter((item, position) => position !== index);
        root.discard([removed]);
    }

    // Hands over the pending attachments and clears the list.
    function dropSent(sent) {
        root.items = root.items.filter(item => !sent.includes(item));
        root.discard(sent);
    }

    function discard(items) {
        for (const item of items) {
            if (item?.kind === "image") Quickshell.execDetached(["rm", "-f", item.path]);
        }
    }

    // ============================
    // Prompt format
    // ============================
    function textBlock(item) {
        return `<attached source="${item.source}">\n${item.text}\n</attached>\n\n`;
    }

    function buildPrompt(items, text) {
        const blocks = items.filter(item => item.kind === "text").map(item => root.textBlock(item));
        return blocks.join("") + text;
    }

    function promptFiles(items) {
        return items.filter(item => item.kind === "image").map(item => ({ uri: `file://${item.path}`, name: "clipboard.png" }));
    }

    // Splits a sent prompt back into its attached blocks and the text the user typed.
    function splitPrompt(prompt) {
        const attachedText = root.attachedBlocks.exec(prompt)?.[0] ?? "";
        const count = attachedText.split("<attached source=").length - 1;
        return { text: prompt.slice(attachedText.length), attachedText: attachedText, count: count };
    }

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: root.readResult(this.text)
        }
        stderr: StdioCollector { id: readError }
    }
}
