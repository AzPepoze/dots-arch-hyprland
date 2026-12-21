import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RippleButton {
    id: root
    required property int edgeGap
    required property Item boundary
    readonly property var currentModel: root.findCurrentModel()
    readonly property var providerGroups: root.groupByProvider(Ai.models)
    readonly property string emptyText: Translation.tr("No models. Run `opencode auth login` in a terminal, then reopen.")
    readonly property real maxPopupHeight: root.boundary.height - root.edgeGap - root.mapToItem(root.boundary, 0, root.height + 4).y

    implicitHeight: 28
    colBackground: Appearance.colors.colLayer2
    onClicked: root.openPopup()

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

    function isSameModel(model, ref) {
        return model.ref.id === ref?.id && model.ref.providerID === ref?.providerID;
    }

    function isCurrentModel(model) {
        return root.isSameModel(model, Ai.currentModelRef);
    }

    function findCurrentModel() {
        return Ai.models.find(model => root.isCurrentModel(model)) ?? null;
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

    function openPopup() {
        Ai.refreshModels();
        popup.open();
    }

    function closePopup() {
        popup.close();
    }

    function pick(model) {
        Ai.chooseModel(model.ref);
        root.closePopup();
    }

    Popup {
        id: popup
        y: root.height + 4
        z: 9999
        width: 280
        padding: 8
        height: Math.min(implicitHeight, root.maxPopupHeight)
        background: Rectangle {
            color: Appearance.colors.colLayer1Base
            radius: Appearance.rounding.normal
            border.width: 1
            border.color: Appearance.colors.colOutline
        }

        contentItem: StyledFlickable {
            id: popupList
            clip: true
            implicitHeight: popupColumn.implicitHeight
            contentWidth: width
            contentHeight: popupColumn.implicitHeight

            ColumnLayout {
                id: popupColumn
                width: popupList.width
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
                                    MaterialSymbol {
                                        iconSize: Appearance.font.pixelSize.small
                                        opacity: root.isCurrentModel(modelData) ? 1 : 0
                                        color: Appearance.colors.colOnLayer2
                                        text: "check"
                                    }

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
}
