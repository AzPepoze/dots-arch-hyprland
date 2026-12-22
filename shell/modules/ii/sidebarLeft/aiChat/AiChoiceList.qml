import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    property var items: []
    property bool searchable: false
    property string emptyText: ""
    property int currentIndex: 0
    property real maxListHeight: 240
    readonly property string query: searchField.text
    readonly property var visibleItems: root.filterItems(root.items, root.query)
    readonly property real detailMaxWidthRatio: 0.55
    readonly property int rowHeight: 32

    signal chosen(string key)
    signal closeRequested()

    spacing: 4
    onVisibleItemsChanged: root.currentIndex = 0
    onSearchableChanged: root.focusSearch()
    Component.onCompleted: root.focusSearch()

    function filterItems(items, query) {
        if (!root.searchable) return items;
        const needle = query.toLowerCase();
        return items.filter(item => item.title.toLowerCase().includes(needle) || item.detail.toLowerCase().includes(needle));
    }

    function focusSearch() {
        if (root.searchable) searchField.forceActiveFocus();
    }

    function moveSelection(step) {
        const last = root.visibleItems.length - 1;
        root.currentIndex = Math.max(0, Math.min(last, root.currentIndex + step));
        list.positionViewAtIndex(root.currentIndex, ListView.Contain);
    }

    function chooseCurrent() {
        const item = root.visibleItems[root.currentIndex];
        if (item) root.chosen(item.key);
    }

    function handleSearchKey(event) {
        if (event.key === Qt.Key_Up) root.moveSelection(-1);
        else if (event.key === Qt.Key_Down) root.moveSelection(1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.chooseCurrent();
        else if (event.key === Qt.Key_Escape) root.closeRequested();
        else return;
        event.accepted = true;
    }

    ToolbarTextField {
        id: searchField
        Layout.fillWidth: true
        Layout.fillHeight: false
        visible: root.searchable
        leftPadding: 34
        placeholderText: Translation.tr("Search")
        Keys.onPressed: event => root.handleSearchKey(event)

        MaterialSymbol {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            iconSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: "search"
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: root.visibleItems.length === 0
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: root.emptyText
    }

    StyledListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(list.contentHeight, root.maxListHeight)
        visible: root.visibleItems.length > 0
        clip: true
        popin: false
        animateAppearance: false
        spacing: 2
        model: root.visibleItems

        delegate: RippleButton {
            id: row
            required property var modelData
            required property int index
            width: ListView.view.width
            implicitHeight: root.rowHeight
            colBackground: row.index === root.currentIndex ? Appearance.colors.colSecondaryContainer : "transparent"
            onClicked: root.chosen(row.modelData.key)

            contentItem: RowLayout {
                spacing: 6

                MaterialSymbol {
                    visible: row.modelData.checked
                    iconSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer2
                    text: "check"
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colOnLayer2
                    text: row.modelData.title
                }

                StyledText {
                    Layout.maximumWidth: row.width * root.detailMaxWidthRatio
                    visible: row.modelData.detail.length > 0
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    text: row.modelData.detail
                }
            }
        }
    }
}
