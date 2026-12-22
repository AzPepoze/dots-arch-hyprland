pragma ComponentBehavior: Bound

import ".."
import "constants.js" as Constants
import QtQuick

// Picks the view for one block. Its object is passed in and may change its properties while text streams.
Item {
    id: root
    required property var block
    required property bool first

    implicitHeight: loader.implicitHeight
    height: implicitHeight

    Loader {
        id: loader
        width: root.width
        sourceComponent: root.componentFor(root.block.type)
    }

    function componentFor(type) {
        const types = Constants.Style.types;
        if (type === types.heading) return headingComponent;
        if (type === types.paragraph) return paragraphComponent;
        if (type === types.item) return itemComponent;
        if (type === types.quote) return quoteComponent;
        if (type === types.table) return tableComponent;
        if (type === types.code) return codeComponent;
        return ruleComponent;
    }

    Component {
        id: headingComponent
        MdHeading { block: root.block; first: root.first }
    }

    Component {
        id: paragraphComponent
        MdParagraph { block: root.block }
    }

    Component {
        id: itemComponent
        MdListItem { block: root.block }
    }

    Component {
        id: quoteComponent
        MdQuote { block: root.block }
    }

    Component {
        id: tableComponent
        MdTable { block: root.block }
    }

    Component {
        id: codeComponent
        AiCodeBlock { code: root.block.text; lang: root.block.lang }
    }

    Component {
        id: ruleComponent
        MdRule {}
    }
}
