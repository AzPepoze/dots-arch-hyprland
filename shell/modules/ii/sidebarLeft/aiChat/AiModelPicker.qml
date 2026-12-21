import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RippleButton {
    id: root
    readonly property var currentModel: root.findCurrentModel()
    readonly property var providerGroups: root.groupByProvider(Ai.models)
    readonly property string emptyText: Translation.tr("No models. Run `opencode auth login` in a terminal, then reopen.")

    implicitHeight: 28
    colBackground: Appearance.colors.colLayer2
    onClicked: popup.open()

    contentItem: RowLayout {
        spacing: 4

        StyledText {
            Layout.maximumWidth: root.width - 24
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnLayer2
            text: root.currentModel?.name ?? Translation.tr("No model")
        }

        MaterialSymbol {
            iconSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: "arrow_drop_down"
        }
    }

    function findCurrentModel() {
        const ref = Ai.currentModelRef;
        return Ai.models.find(model => model.ref.id === ref?.id && model.ref.providerID === ref?.providerID) ?? null;
    }

    function groupByProvider(models) {
        const groups = [];
        for (const model of models) {
            let group = groups.find(item => item.name === model.providerName);
            if (!group) {
                group = { name: model.providerName, models: [] };
                groups.push(group);
            }
            group.models.push(model);
        }
        return groups;
    }

    function formatContext(tokens) {
        if (tokens <= 0) return "";
        return tokens >= 1000 ? `${Math.round(tokens / 1000)}k` : `${tokens}`;
    }

    function pick(model) {
        Ai.chooseModel(model.ref);
        popup.close();
    }

    Popup {
        id: popup
        y: root.height + 4
        width: 280
        padding: 8
        background: Rectangle {
            color: Appearance.colors.colLayer1
            radius: Appearance.rounding.normal
        }

        contentItem: ColumnLayout {
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                visible: Ai.models.length === 0
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.emptyText
            }

            Repeater {
                model: root.providerGroups

                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: modelData.name
                    }

                    Repeater {
                        model: modelData.models

                        delegate: RippleButton {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            colBackground: Appearance.colors.colLayer2
                            onClicked: root.pick(modelData)

                            contentItem: RowLayout {
                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnLayer2
                                    text: modelData.name
                                }

                                StyledText {
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    color: Appearance.colors.colSubtext
                                    text: root.formatContext(modelData.context)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
