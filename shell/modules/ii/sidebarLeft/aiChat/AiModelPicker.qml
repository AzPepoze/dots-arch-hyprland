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
    readonly property var visibleGroups: root.filterGroups(root.providerGroups, searchField.text)
    readonly property string emptyText: Translation.tr("No models. Run `opencode auth login` in a terminal, then reopen.")
    readonly property string noMatchText: Translation.tr("No models match")
    readonly property real maxPopupHeight: root.boundary.height - root.edgeGap - root.mapToItem(root.boundary, 0, root.height + 4).y
    readonly property real popupPreferredWidth: 280
    readonly property real maxPopupWidth: root.boundary.width - root.edgeGap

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

    function matchesQuery(model, query) {
        const needle = query.toLowerCase();
        const fields = [model.name, model.ref.id, model.providerName];
        return fields.some(field => String(field).toLowerCase().includes(needle));
    }

    function filterGroups(groups, query) {
        return groups
            .map(group => ({ name: group.name, models: group.models.filter(model => root.matchesQuery(model, query)) }))
            .filter(group => group.models.length > 0);
    }

    function firstVisibleModel() {
        const group = root.visibleGroups[0];
        return group ? group.models[0] : null;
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

    function pickFirstVisible() {
        const model = root.firstVisibleModel();
        if (model) root.pick(model);
    }

    Popup {
        id: popup
        y: root.height + 4
        z: 9999
        width: Math.min(root.popupPreferredWidth, root.maxPopupWidth)
        padding: 8
        height: Math.min(implicitHeight, root.maxPopupHeight)
        onOpened: searchField.forceActiveFocus()
        onClosed: searchField.clear()
        background: Rectangle {
            color: Appearance.colors.colLayer1Base
            radius: Appearance.rounding.normal
            border.width: 1
            border.color: Appearance.colors.colOutline
        }

        contentItem: ColumnLayout {
            width: popup.availableWidth
            height: popup.availableHeight
            spacing: 6

            ToolbarTextField {
                id: searchField
                Layout.fillWidth: true
                Layout.fillHeight: false
                leftPadding: 34
                placeholderText: Translation.tr("Search models")
                Keys.onEscapePressed: root.closePopup()
                onAccepted: root.pickFirstVisible()

                MaterialSymbol {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colSubtext
                    text: "search"
                }
            }

            StyledFlickable {
                id: popupList
                Layout.fillWidth: true
                Layout.fillHeight: true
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

                    StyledText {
                        Layout.fillWidth: true
                        visible: Ai.models.length > 0 && root.visibleGroups.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        text: root.noMatchText
                    }

                    Repeater {
                        model: root.visibleGroups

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
}
