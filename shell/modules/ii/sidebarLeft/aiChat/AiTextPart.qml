import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property string text
    readonly property int bodyPixelSize: 14
    readonly property real bodyLineHeight: 1.4

    Layout.fillWidth: true
    spacing: 8

    Repeater {
        model: StringUtils.splitMarkdownBlocks(root.text).filter(block => block.type === "code" || block.content.trim().length > 0)

        delegate: ColumnLayout {
            id: blockColumn
            required property var modelData
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: blockColumn.modelData.type === "code" ? [] : blockColumn.modelData.content.split(/\n\s*\n/).filter(paragraph => paragraph.trim().length > 0)

                delegate: TextEdit {
                    required property string modelData
                    Layout.fillWidth: true
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.MarkdownText
                    font.family: Appearance.font.family.main
                    font.pixelSize: root.bodyPixelSize
                    lineHeight: root.bodyLineHeight
                    color: Appearance.colors.colOnLayer1
                    text: modelData
                }
            }

            AiCodeBlock {
                visible: blockColumn.modelData.type === "code"
                code: blockColumn.modelData.type === "code" ? blockColumn.modelData.content : ""
                lang: blockColumn.modelData.lang ?? ""
            }
        }
    }
}
