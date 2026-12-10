import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

WindowDialog {
    id: root
    // Never wider than the sidebar it opens in.
    backgroundWidth: Math.min(480, root.width - 24)

    property bool editing: false
    property int editIndex: -1
    property var fetchedIds: []
    property var selectedIds: []
    property string statusText: ""
    property string fetchOutput: ""
    property string fetchError: ""

    readonly property var providers: Config.options.ai.providers
    readonly property string savedKeyId: providers[editIndex]?.keyId ?? ""
    readonly property bool hasSavedKey: (Ai.apiKeys[savedKeyId] ?? "").length > 0
    readonly property string trimmedName: nameField.text.trim()
    readonly property string keyId: Ai.providerKeyId(trimmedName)
    readonly property string trimmedBaseUrl: baseUrlField.text.trim()
    readonly property bool nameTaken: providers.some((provider, index) => index !== editIndex && provider.keyId === keyId)
    readonly property bool canSave: trimmedName.length > 0 && trimmedBaseUrl.length > 0 && !nameTaken
    readonly property var visibleIds: fetchedIds.filter(id => id.toLowerCase().includes(filterField.text.trim().toLowerCase()))

    function openEditor(index) {
        const provider = providers[index];
        root.editIndex = index;
        nameField.text = provider?.name ?? "";
        baseUrlField.text = provider?.baseUrl ?? "";
        apiKeyField.text = "";
        filterField.text = "";
        root.fetchedIds = provider?.models ?? [];
        root.selectedIds = root.fetchedIds.slice();
        root.statusText = "";
        root.editing = true;
    }

    function toggleModel(modelId) {
        if (root.selectedIds.includes(modelId)) root.selectedIds = root.selectedIds.filter(id => id !== modelId);
        else root.selectedIds = root.selectedIds.concat([modelId]);
    }

    function fetchModels() {
        root.fetchOutput = "";
        root.fetchError = "";
        root.statusText = Translation.tr("Fetching models...");
        fetchProc.environment = { "API_KEY": apiKeyField.text.trim() };
        fetchProc.exec(["bash", listModelsScript, trimmedBaseUrl]);
    }

    function handleFetchExit(exitCode) {
        if (exitCode !== 0) {
            root.statusText = Translation.tr("Fetch failed: %1").arg(root.fetchError || Translation.tr("unknown error"));
            return;
        }
        root.fetchedIds = JSON.parse(root.fetchOutput);
        root.statusText = Translation.tr("%1 models found").arg(root.fetchedIds.length);
    }

    function deleteProvider() {
        if (root.savedKeyId.length > 0) KeyringStorage.setNestedField(["apiKeys", root.savedKeyId], "");
        const updated = root.providers.filter((provider, index) => index !== root.editIndex);
        Config.options.ai.providers = updated;
        root.editing = false;
    }

    function saveProvider() {
        const typedKey = apiKeyField.text.trim();
        const previousKey = Ai.apiKeys[savedKeyId] ?? "";
        if (typedKey.length > 0) KeyringStorage.setNestedField(["apiKeys", keyId], typedKey);
        else if (previousKey.length > 0 && savedKeyId !== keyId) KeyringStorage.setNestedField(["apiKeys", keyId], previousKey);

        const provider = {
            "name": trimmedName,
            "baseUrl": trimmedBaseUrl,
            "keyId": keyId,
            "models": root.selectedIds,
        };
        const updated = root.providers.slice();
        if (root.editIndex >= 0) updated[root.editIndex] = provider;
        else updated.push(provider);
        Config.options.ai.providers = updated;
        root.editing = false;
    }

    readonly property string listModelsScript: FileUtils.trimFileProtocol(`${Directories.scriptPath}/ai/list-models.sh`)

    Process {
        id: fetchProc
        stdout: SplitParser {
            onRead: data => root.fetchOutput = data
        }
        stderr: SplitParser {
            onRead: data => root.fetchError = data
        }
        onExited: exitCode => root.handleFetchExit(exitCode)
    }

    ColumnLayout {
        visible: !root.editing
        Layout.fillWidth: true
        spacing: 8

        WindowDialogTitle {
            text: Translation.tr("AI providers")
        }

        WindowDialogSeparator {}

        StyledText {
            visible: root.providers.length === 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Translation.tr("No providers yet. Add one with an OpenAI-compatible base URL.")
            color: Appearance.colors.colSubtext
        }

        Repeater {
            model: root.providers
            delegate: RowLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: modelData.name
                        elide: Text.ElideRight
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: (modelData.models.length === 1 ? Translation.tr("%1 model") : Translation.tr("%1 models")).arg(modelData.models.length)
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colSubtext
                    }
                }

                DialogButton {
                    buttonText: Translation.tr("Edit")
                    onClicked: root.openEditor(index)
                }
            }
        }

        WindowDialogButtonRow {
            Item { Layout.fillWidth: true }

            DialogButton {
                buttonText: Translation.tr("Add")
                onClicked: root.openEditor(-1)
            }
            DialogButton {
                buttonText: Translation.tr("Close")
                onClicked: root.dismiss()
            }
        }
    }

    ColumnLayout {
        visible: root.editing
        Layout.fillWidth: true
        spacing: 8

        WindowDialogTitle {
            text: root.editIndex >= 0 ? Translation.tr("Edit provider") : Translation.tr("Add provider")
        }

        WindowDialogSeparator {}

        MaterialTextField {
            id: nameField
            Layout.fillWidth: true
            placeholderText: Translation.tr("Name")
        }

        MaterialTextField {
            id: baseUrlField
            Layout.fillWidth: true
            placeholderText: Translation.tr("Base URL (e.g. https://host/v1)")
        }

        MaterialTextField {
            id: apiKeyField
            Layout.fillWidth: true
            echoMode: TextInput.Password
            placeholderText: root.hasSavedKey ? Translation.tr("API key saved (leave empty to keep)") : Translation.tr("API key (optional)")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            DialogButton {
                buttonText: Translation.tr("Fetch models")
                enabled: root.trimmedBaseUrl.length > 0 && !fetchProc.running
                onClicked: root.fetchModels()
            }
            StyledText {
                Layout.fillWidth: true
                text: root.statusText
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
            }
        }

        MaterialTextField {
            id: filterField
            Layout.fillWidth: true
            placeholderText: Translation.tr("filter...")
        }

        StyledListView {
            id: modelList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 240)
            clip: true
            spacing: 2
            model: root.visibleIds

            delegate: RippleButton {
                id: modelButton
                required property string modelData
                width: modelList.width
                implicitHeight: 34
                buttonRadius: Appearance.rounding.small
                toggled: root.selectedIds.includes(modelData)
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                onClicked: root.toggleModel(modelData)

                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    MaterialSymbol {
                        text: modelButton.toggled ? "check_box" : "check_box_outline_blank"
                        iconSize: Appearance.font.pixelSize.larger
                        color: modelButton.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: modelButton.modelData
                        elide: Text.ElideRight
                        color: modelButton.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                    }
                }
            }
        }

        WindowDialogButtonRow {
            DialogButton {
                visible: root.editIndex >= 0
                buttonText: Translation.tr("Delete")
                onClicked: root.deleteProvider()
            }
            Item { Layout.fillWidth: true }

            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: root.editing = false
            }
            DialogButton {
                buttonText: Translation.tr("Save")
                enabled: root.canSave
                onClicked: root.saveProvider()
            }
        }
    }
}
