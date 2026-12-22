pragma ComponentBehavior: Bound

import "constants.js" as Constants
import qs.modules.common
import QtQuick

Item {
    id: root
    required property var block

    readonly property var table: Constants.Style.table
    readonly property var body: Constants.Style.body
    readonly property var allRows: [root.block.header].concat(root.block.rows)
    readonly property var columnWidths: root.measureColumns()
    readonly property real tableWidth: root.columnWidths.reduce((sum, width) => sum + width, 0)

    width: parent.width
    implicitHeight: frame.height + root.table.bottomGap

    FontMetrics {
        id: bodyMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: root.body.pixelSize
    }

    FontMetrics {
        id: headerMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: root.body.pixelSize
        font.weight: Font.DemiBold
    }

    Flickable {
        id: scroller
        width: root.width
        height: frame.height
        clip: true
        contentWidth: frame.width
        contentHeight: frame.height
        flickableDirection: Flickable.HorizontalFlick

        Rectangle {
            id: frame
            width: root.tableWidth
            height: grid.height
            color: "transparent"
            border.width: root.table.lineWidth
            border.color: Appearance.colors.colOutlineVariant
            clip: true

            Column {
                id: grid
                width: frame.width
                height: childrenRect.height

                Repeater {
                    model: root.allRows

                    delegate: Row {
                        id: rowItem
                        required property var modelData
                        required property int index

                        width: grid.width
                        height: childrenRect.height

                        Repeater {
                            model: root.block.header.length

                            delegate: Rectangle {
                                id: cell
                                required property int index

                                width: root.columnWidths[cell.index]
                                height: cellText.implicitHeight + root.table.cellPadY * 2
                                color: rowItem.index === 0 ? Appearance.colors.colLayer2 : "transparent"
                                border.width: root.table.lineWidth
                                border.color: Appearance.colors.colOutlineVariant

                                MdInline {
                                    id: cellText
                                    x: root.table.cellPadX
                                    y: root.table.cellPadY
                                    width: cell.width - root.table.cellPadX * 2
                                    markdown: root.cellAt(rowItem.modelData, cell.index)
                                    font.pixelSize: root.body.pixelSize
                                    font.weight: rowItem.index === 0 ? Font.DemiBold : Font.Normal
                                    horizontalAlignment: root.alignmentAt(cell.index)
                                    lineRatio: root.body.lineHeight
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    function measureColumns() {
        const widths = [];
        for (let column = 0; column < root.block.header.length; column++) {
            widths.push(root.widestCell(column) + root.table.cellPadX * 2);
        }
        return widths;
    }

    function widestCell(column) {
        let widest = 0;
        for (let row = 0; row < root.allRows.length; row++) {
            const cell = root.cellAt(root.allRows[row], column);
            const isHeader = row === 0;
            const metrics = isHeader ? headerMetrics : bodyMetrics;
            widest = Math.max(widest, Math.ceil(metrics.advanceWidth(cell)));
        }
        return widest;
    }

    function cellAt(row, column) {
        if (!row || column >= row.length) return "";
        return row[column];
    }

    function alignmentAt(column) {
        const align = root.block.align[column];
        if (align === "center") return Text.AlignHCenter;
        if (align === "right") return Text.AlignRight;
        return Text.AlignLeft;
    }
}
