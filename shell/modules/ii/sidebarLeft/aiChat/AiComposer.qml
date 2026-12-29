import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import "AiFormat.js" as AiFormat

Rectangle {
    id: root
    property bool compact: false
    property bool showSessionButton: true
    property bool chatShown: true
    property real maxPanelHeight: 240
    property string openPanel: ""
    property string noticeText: ""
    property bool deleteArmed: false
    readonly property string currentText: input.text
    readonly property var panelItems: root.buildPanelItems(root.openPanel)
    readonly property int cardPadding: 8
    readonly property int maxInputHeight: 140
    readonly property int noticeDuration: 4000
    readonly property int modelNameMaxWidth: 160
    readonly property var commandPattern: /^\/(\S*)$/
    readonly property var commandLinePattern: /^\/(\S+)\s*([\s\S]*)$/
    readonly property bool hasChat: root.chatShown && Ai.currentSessionId.length > 0
    readonly property var visibleBuiltins: root.builtinCommands.filter(command => root.isAvailable(command))

    signal sessionsRequested()
    signal newChatRequested()
    signal fullscreenRequested()
    signal aboutToSend()

    color: Appearance.colors.colLayer2
    radius: Appearance.rounding.normal
    implicitHeight: column.implicitHeight + 2 * root.cardPadding

    // ============================
    // Config
    // ============================
    readonly property var builtinCommands: [
        { name: "new", description: Translation.tr("Start a new chat"), needsChat: false, takesText: false, action: rest => root.newChatRequested() },
        { name: "compact", description: Translation.tr("Summarize the chat to free up context"), needsChat: true, takesText: false, action: rest => Ai.compactChat() },
        { name: "fork", description: Translation.tr("Copy this chat into a new one"), needsChat: true, takesText: false, action: rest => Ai.forkChat() },
        { name: "undo", description: Translation.tr("Take back your last message"), needsChat: true, takesText: false, action: rest => Ai.undoLast() },
        { name: "models", description: Translation.tr("Choose a model"), needsChat: false, takesText: false, action: rest => root.openPanelNamed("models") },
        { name: "effort", description: Translation.tr("Choose the thinking effort"), needsChat: false, takesText: false, action: rest => root.runEffortCommand(rest) },
        { name: "sessions", description: Translation.tr("Show your chats"), needsChat: false, takesText: false, action: rest => root.sessionsRequested() },
        { name: "rename", description: Translation.tr("Rename this chat"), needsChat: true, takesText: true, action: rest => Ai.renameSession(Ai.currentSessionId, rest) },
        { name: "delete", description: Translation.tr("Delete this chat"), needsChat: true, takesText: false, action: rest => root.deleteChat() }
    ]

    // ============================
    // Types
    // ============================
    // Panel item: { key, title, detail, checked }
    // Command: { name, description, needsChat, takesText, action(rest) }

    // ============================
    // Helpers
    // ============================
    function choiceItem(key, title, detail, checked) {
        return { key: key, title: title, detail: detail, checked: checked };
    }

    // Commands that change a chat are off while no chat is on screen.
    function isAvailable(command) {
        if (command.needsChat && !root.hasChat) return false;
        return command.name !== "sessions" || root.showSessionButton;
    }

    function findBuiltin(name) {
        return root.visibleBuiltins.find(command => command.name === name) ?? null;
    }

    function isBuiltinName(name) {
        return root.builtinCommands.some(command => command.name === name);
    }

    function isOpenCodeCommand(name) {
        return Ai.commands.some(command => command.name === name);
    }

    function allCommands() {
        const openCode = Ai.commands.filter(command => !root.isBuiltinName(command.name));
        return [...root.visibleBuiltins, ...openCode];
    }

    function isFullCommandText(text) {
        return root.allCommands().some(command => "/" + command.name === text.trim());
    }

    function typedName() {
        const match = root.commandPattern.exec(root.currentText);
        return match ? match[1] : "";
    }

    function parseCommand(text) {
        const match = text.trim().match(root.commandLinePattern);
        if (!match) return null;
        return { name: match[1], rest: match[2].trim() };
    }

    function hasContent() {
        return root.currentText.trim().length > 0 || AiAttachments.items.length > 0;
    }

    function attachmentTitle(item) {
        if (item.kind === "image") return Translation.tr("Clipboard image");
        if (item.source === AiAttachments.sourceSelection) return Translation.tr("Selected text");
        return Translation.tr("Clipboard");
    }

    function modelKey(model) {
        return `${model.ref.providerID}/${model.ref.id}`;
    }

    function isCurrentModel(model) {
        return model.ref.id === Ai.currentModelRef?.id && model.ref.providerID === Ai.currentModelRef?.providerID;
    }

    function modelDetail(model) {
        const context = model.context > 0 ? AiFormat.formatTokens(model.context) : "";
        return [model.providerName, context].filter(part => part.length > 0).join(" · ");
    }

    function modelLabel() {
        return Ai.currentModel?.name ?? Translation.tr("No model");
    }

    function effortLabel() {
        return Ai.effort.length > 0 ? Ai.effort : Translation.tr("Default");
    }

    function pickerLabel(panel) {
        return panel === "models" ? root.modelLabel() : root.effortLabel();
    }

    function commandItem(command) {
        return root.choiceItem(command.name, "/" + command.name, command.description ?? "", false);
    }

    function commandItems() {
        const needle = root.typedName();
        const matching = root.allCommands().filter(command => command.name.includes(needle));
        const prefixed = matching.filter(command => command.name.startsWith(needle));
        const others = matching.filter(command => !command.name.startsWith(needle));
        return [...prefixed, ...others].map(command => root.commandItem(command));
    }

    function modelItems() {
        return Ai.models.map(model => root.choiceItem(root.modelKey(model), model.name, root.modelDetail(model), root.isCurrentModel(model)));
    }

    function effortItems() {
        const defaultItem = root.choiceItem("", Translation.tr("Default"), "", Ai.effort === "");
        const levels = Ai.effortLevels.map(level => root.choiceItem(level, level, "", level === Ai.effort));
        return [defaultItem, ...levels];
    }

    function attachItems() {
        return [
            root.choiceItem(AiAttachments.sourceClipboard, Translation.tr("Clipboard"), "", false),
            root.choiceItem(AiAttachments.sourceSelection, Translation.tr("Selected text"), "", false)
        ];
    }

    function buildPanelItems(panel) {
        if (panel === "commands") return root.commandItems();
        if (panel === "models") return root.modelItems();
        if (panel === "effort") return root.effortItems();
        if (panel === "attach") return root.attachItems();
        return [];
    }

    function emptyTextFor(panel) {
        if (panel === "models") return Translation.tr("No models. Run `opencode auth login` in a terminal, then reopen.");
        return "";
    }

    // ============================
    // State
    // ============================
    function setText(text) {
        input.text = text;
        input.cursorPosition = input.length;
    }

    function clearText() {
        input.clear();
    }

    function focusInput() {
        input.forceActiveFocus();
    }

    function showNotice(text) {
        root.noticeText = text;
        noticeTimer.restart();
    }

    function clearNotice() {
        noticeTimer.stop();
        root.noticeText = "";
        root.deleteArmed = false;
    }

    function openPanelNamed(panel) {
        root.openPanel = panel;
    }

    function togglePanel(panel) {
        root.openPanel = root.openPanel === panel ? "" : panel;
    }

    function closePanel() {
        root.openPanel = "";
    }

    // Reads the box itself: currentText has not updated yet inside its text change handler.
    function syncCommandsPanel() {
        if (root.commandPattern.test(input.text)) root.openPanel = "commands";
        else if (root.openPanel === "commands") root.openPanel = "";
    }

    onOpenPanelChanged: {
        if (root.openPanel === "models") Ai.refreshModels();
        if (root.openPanel === "commands") Ai.refreshCommands();
    }

    Timer {
        id: noticeTimer
        interval: root.noticeDuration
        onTriggered: root.clearNotice()
    }

    Connections {
        target: AiAttachments
        function onNoticeRequested(text) {
            root.showNotice(text);
        }
    }

    Connections {
        target: Ai
        function onNoticeRequested(text) {
            root.showNotice(text);
        }
    }

    // ============================
    // Choices
    // ============================
    function chooseInPanel(key) {
        const panel = root.openPanel;
        root.closePanel();
        if (panel === "commands") root.chooseCommand(key);
        else if (panel === "models") root.chooseModel(key);
        else if (panel === "effort") Ai.chooseEffort(key);
        else if (panel === "attach") AiAttachments.attach(key);
        if (root.openPanel === "") root.focusInput();
    }

    function chooseCurrentInPanel() {
        panelLoader.item?.chooseCurrent();
    }

    function chooseCommand(name) {
        const builtin = root.findBuiltin(name);
        if (builtin && !builtin.takesText) root.runBuiltin(builtin, "");
        else root.setText("/" + name + " ");
    }

    function chooseModel(key) {
        const model = Ai.models.find(item => root.modelKey(item) === key);
        if (model) Ai.chooseModel(model.ref);
    }

    // ============================
    // Commands
    // ============================
    function runBuiltin(command, rest) {
        if (command.takesText && rest.length === 0) return;
        root.clearText();
        command.action(rest);
    }

    function runEffortCommand(level) {
        if (level.length === 0) root.openPanelNamed("effort");
        else if (Ai.effortLevels.includes(level)) Ai.chooseEffort(level);
        else root.showNotice(Translation.tr("This model has no such effort level"));
    }

    function armDelete() {
        root.deleteArmed = true;
        root.setText("/delete");
        // The text "/delete" matches the command pattern, which would reopen the list.
        root.closePanel();
        root.showNotice(Translation.tr("Press Enter again to delete this chat"));
    }

    function deleteChat() {
        if (!root.deleteArmed) {
            root.armDelete();
            return;
        }
        root.clearNotice();
        if (Ai.currentSessionId.length > 0) Ai.deleteSession(Ai.currentSessionId);
    }

    function runOpenCodeCommand(command) {
        root.aboutToSend();
        Ai.runCommand(command.name, command.rest);
        root.clearText();
    }

    function sendMessage() {
        if (!root.hasContent()) return;
        const text = root.currentText;
        root.aboutToSend();
        Ai.sendUserMessage(text, () => root.clearSentText(text));
    }

    function clearSentText(sent) {
        if (root.currentText === sent) root.clearText();
    }

    // Keeps the text when the server cannot take it yet.
    function sendWhenReady(send) {
        if (Ai.serverReady) return send();
        if (Ai.serverError.length > 0) return root.showNotice(Ai.serverError);
        root.showNotice(Translation.tr("OpenCode is still starting, try again in a moment"));
    }

    function submit() {
        const command = root.parseCommand(root.currentText);
        const builtin = command ? root.findBuiltin(command.name) : null;
        if (builtin) root.runBuiltin(builtin, command.rest);
        else if (command && root.isBuiltinName(command.name)) root.showNotice(Translation.tr("/%1 is not available here").arg(command.name));
        else if (command && root.isOpenCodeCommand(command.name)) root.sendWhenReady(() => root.runOpenCodeCommand(command));
        else root.sendWhenReady(() => root.sendMessage());
    }

    // ============================
    // Keys
    // ============================
    function handleReturn() {
        const choosing = root.openPanel === "commands" && root.panelItems.length > 0;
        if (choosing && !root.isFullCommandText(root.currentText)) root.chooseCurrentInPanel();
        else root.submit();
    }

    function handleInputKey(event) {
        const isReturn = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        const isShift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const commandsOpen = root.openPanel === "commands";
        if (isReturn && !isShift) root.handleReturn();
        else if (commandsOpen && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) root.moveCommandSelection(event.key === Qt.Key_Down ? 1 : -1);
        else if (commandsOpen && event.key === Qt.Key_Tab) root.chooseCurrentInPanel();
        else if (root.openPanel !== "" && event.key === Qt.Key_Escape) root.closePanel();
        else return;
        event.accepted = true;
    }

    function moveCommandSelection(step) {
        panelLoader.item?.moveSelection(step);
    }

    // ============================
    // Layout
    // ============================
    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: root.cardPadding
        spacing: 6

        Loader {
            id: panelLoader
            Layout.fillWidth: true
            active: root.openPanel !== ""
            visible: active
            sourceComponent: panelComponent
        }

        Component {
            id: panelComponent

            AiChoiceList {
                width: panelLoader.width
                items: root.panelItems
                searchable: root.openPanel === "models"
                maxListHeight: root.maxPanelHeight
                emptyText: root.emptyTextFor(root.openPanel)
                onChosen: key => root.chooseInPanel(key)
                onCloseRequested: root.closePanel()
            }
        }

        Flow {
            id: chips
            Layout.fillWidth: true
            visible: AiAttachments.items.length > 0
            spacing: 4

            Repeater {
                model: AiAttachments.items

                delegate: RippleButton {
                    required property var modelData
                    required property int index
                    implicitHeight: 24
                    colBackground: Appearance.colors.colLayer1Base
                    onClicked: AiAttachments.remove(index)

                    contentItem: RowLayout {
                        spacing: 4

                        StyledText {
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colOnLayer1
                            text: root.attachmentTitle(modelData)
                        }

                        MaterialSymbol {
                            iconSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colSubtext
                            text: "close"
                        }
                    }
                }
            }
        }

        StyledFlickable {
            id: inputScroll
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(input.implicitHeight, root.maxInputHeight)
            clip: true
            contentWidth: width
            contentHeight: input.implicitHeight

            function showCursor() {
                const cursor = input.cursorRectangle;
                if (cursor.y < inputScroll.contentY) inputScroll.contentY = cursor.y;
                const cursorBottom = cursor.y + cursor.height;
                if (cursorBottom > inputScroll.contentY + inputScroll.height) inputScroll.contentY = cursorBottom - inputScroll.height;
            }

            StyledTextArea {
                id: input
                width: inputScroll.width
                height: implicitHeight
                background: null
                wrapMode: TextEdit.Wrap
                font.pixelSize: Appearance.font.pixelSize.small
                placeholderText: Translation.tr("Message, or / for commands")
                Component.onCompleted: input.cursorPosition = input.length
                onTextChanged: root.syncCommandsPanel()
                onCursorRectangleChanged: inputScroll.showCursor()
                Keys.onPressed: event => root.handleInputKey(event)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            AiMessageControlButton {
                buttonIcon: "attach_file"
                activated: root.openPanel === "attach"
                onClicked: root.togglePanel("attach")
            }

            Repeater {
                model: ["models", "effort"]

                delegate: RippleButton {
                    required property string modelData
                    visible: modelData === "models" || Ai.effortLevels.length > 0
                    implicitHeight: 28
                    colBackground: Appearance.colors.colLayer2
                    onClicked: root.togglePanel(modelData)

                    contentItem: RowLayout {
                        spacing: 4

                        StyledText {
                            Layout.maximumWidth: root.modelNameMaxWidth
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colOnLayer2
                            text: root.pickerLabel(modelData)
                        }

                        MaterialSymbol {
                            iconSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colSubtext
                            text: "arrow_drop_down"
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            AiMessageControlButton {
                visible: root.compact
                buttonIcon: "add"
                onClicked: root.newChatRequested()
            }

            AiMessageControlButton {
                visible: root.compact
                buttonIcon: "open_in_full"
                onClicked: root.fullscreenRequested()
            }

            StyledText {
                visible: text.length > 0
                Layout.alignment: Qt.AlignVCenter
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
                text: AiFormat.contextText(Ai.contextUsed, Ai.contextLimit)
            }

            RippleButton {
                implicitWidth: 32
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colPrimary
                colBackgroundHover: Appearance.colors.colPrimaryHover
                enabled: Ai.busy || root.hasContent()
                onClicked: Ai.busy ? Ai.stop() : root.submit()

                contentItem: MaterialSymbol {
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    color: Appearance.colors.colOnPrimary
                    text: Ai.busy ? "stop" : "arrow_upward"
                }
            }
        }
    }
}
