pragma ComponentBehavior: Bound

import "markdown"
import "markdown/blocks.js" as Blocks
import qs.modules.common
import QtQuick
import Quickshell

Item {
    id: root
    required property string text
    property bool streaming: false

    property var parser: Blocks.createParser()
    property var blocks: []

    implicitHeight: column.height

    function refreshBlocks() {
        root.blocks = Blocks.update(root.parser, root.text);
    }

    onTextChanged: root.refreshBlocks()
    Component.onCompleted: root.refreshBlocks()

    Column {
        id: column
        width: root.width
        height: childrenRect.height

        Repeater {
            model: ScriptModel {
                objectProp: "key"
                values: root.blocks
            }

            delegate: MdBlock {
                required property var modelData
                required property int index

                width: column.width
                block: modelData
                first: index === 0
            }
        }
    }
}
