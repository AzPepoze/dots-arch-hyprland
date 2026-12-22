import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import QtQuick
import QtQuick.Layouts
import "AiTurns.js" as AiTurns

ColumnLayout {
    id: root
    required property var parts
    property bool live: false
    property var permissions: []
    property bool expanded: false

    readonly property string separator: " · "
    readonly property var toolParts: root.parts.filter(part => part.type === "tool")
    readonly property var pendingParts: root.toolParts.filter(part => root.permissionFor(part) !== null)
    readonly property string label: root.joinLabel()

    Layout.fillWidth: true
    spacing: 2

    function permissionFor(part) {
        return root.permissions.find(request => request.metadata?.callID === part.id) ?? null;
    }

    function thoughtLabels() {
        const count = root.parts.filter(part => part.type === "reasoning").length;
        if (count === 0) return [];
        return [count === 1 ? Translation.tr("1 thought") : Translation.tr("%1 thoughts").arg(count)];
    }

    function toolLabels() {
        return AiTurns.countTools(root.parts).map(tool => `${tool.count} ${tool.name}`);
    }

    function failedSuffix() {
        const failed = root.toolParts.filter(part => part.status === "error").length;
        if (failed === 0) return "";
        return root.separator + Translation.tr("%1 failed").arg(failed);
    }

    function runningToolName() {
        const last = root.parts[root.parts.length - 1];
        if (last.type !== "tool" || last.status === "completed" || last.status === "error") return "";
        return AiTurns.toolNames(last)[0];
    }

    function liveText() {
        const name = root.runningToolName();
        if (name.length === 0) return Translation.tr("Thinking…");
        return Translation.tr("Running %1…").arg(name);
    }

    function liveSuffix() {
        if (!root.live) return "";
        return root.separator + root.liveText();
    }

    function joinLabel() {
        const counts = root.thoughtLabels().concat(root.toolLabels()).join(", ");
        return counts + root.failedSuffix() + root.liveSuffix();
    }

    RippleButton {
        Layout.fillWidth: true
        implicitHeight: 24
        leftPadding: 0
        rightPadding: 0
        colBackground: "transparent"
        onClicked: root.expanded = !root.expanded

        contentItem: RowLayout {
            spacing: 6

            StyledText {
                Layout.preferredWidth: 12
                Layout.maximumWidth: 12
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.expanded ? "\u2212" : "+"
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignLeft
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.label
            }

            AiSpinner {
                visible: root.live
            }
        }
    }

    Repeater { // A pending permission is answered without opening the group
        model: root.pendingParts

        delegate: ColumnLayout {
            id: pendingItem
            required property var modelData
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                font.family: Appearance.font.family.monospace
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: AiTurns.toolNames(pendingItem.modelData).join(", ")
            }

            AiPermissionButtons {
                Layout.fillWidth: true
                onDecided: decision => Ai.replyPermission(root.permissionFor(pendingItem.modelData).id, decision)
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        visible: root.expanded
        spacing: 2

        Repeater {
            model: ScriptModel {
                values: root.parts
            }

            delegate: Item {
                id: rowItem
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: rowLoader.item?.implicitHeight ?? 0

                Loader {
                    id: rowLoader
                    width: rowItem.width
                    sourceComponent: rowItem.modelData.type === "tool" ? toolComponent : reasoningComponent
                }

                Component {
                    id: reasoningComponent
                    AiReasoningPart {
                        part: rowItem.modelData
                        startExpanded: root.parts.length === 1
                    }
                }

                Component {
                    id: toolComponent
                    AiToolRow {
                        part: rowItem.modelData
                        startExpanded: root.parts.length === 1
                    }
                }
            }
        }
    }
}
