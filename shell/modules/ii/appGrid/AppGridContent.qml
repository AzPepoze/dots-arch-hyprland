pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.appGrid
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property AppGridConstants constants: AppGridConstants {}
    readonly property int pageSize: constants.columns * constants.rows
    readonly property int pageCount: Math.ceil(apps.length / pageSize)
    readonly property int currentPage: Math.floor(selectedIndex / pageSize)

    readonly property var apps: AppSearch.filterByName(searchField.text)
    property int selectedIndex: 0

    signal closeRequested()

    // ============================
    // Helpers
    // ============================

    function pageStart(page) {
        return page * root.pageSize;
    }

    function pageLast(page) {
        return Math.min(root.pageStart(page) + root.pageSize, root.apps.length) - 1;
    }

    function pageExists(page) {
        return page >= 0 && page < root.pageCount;
    }

    function selectOnPage(page, index) {
        root.selectedIndex = Math.max(root.pageStart(page), Math.min(index, root.pageLast(page)));
    }

    function localIndex() {
        return root.selectedIndex - root.pageStart(root.currentPage);
    }

    // ============================
    // Main logic
    // ============================

    function reset() {
        searchField.clear();
        root.selectedIndex = 0;
    }

    function goToPage(page) {
        root.selectOnPage(page, root.pageStart(page));
    }

    function slidePage(delta) {
        const page = root.currentPage + delta;
        if (root.pageExists(page)) root.goToPage(page);
    }

    function pageReached(page) {
        if (root.pageExists(page) && page !== root.currentPage) root.goToPage(page);
    }

    function moveRow(delta) {
        const row = Math.floor(root.localIndex() / root.constants.columns) + delta;
        if (row < 0 || row >= root.constants.rows) return;
        const column = root.localIndex() % root.constants.columns;
        root.selectOnPage(root.currentPage, root.pageStart(root.currentPage) + row * root.constants.columns + column);
    }

    function moveToNeighbourPage(delta) {
        const page = root.currentPage + delta;
        if (!root.pageExists(page)) return;
        const row = Math.floor(root.localIndex() / root.constants.columns);
        const column = delta > 0 ? 0 : root.constants.columns - 1;
        root.selectOnPage(page, root.pageStart(page) + row * root.constants.columns + column);
    }

    function moveColumn(delta) {
        const column = root.localIndex() % root.constants.columns + delta;
        const inSameRow = column >= 0 && column < root.constants.columns;
        if (inSameRow) root.selectOnPage(root.currentPage, root.selectedIndex + delta);
        else root.moveToNeighbourPage(delta);
    }

    function launchIndex(index) {
        const entry = root.apps[index];
        if (!entry) return;
        AppSearch.launch(entry);
        root.closeRequested();
    }

    function slideForWheel(event) {
        if (wheelCooldownTimer.running) return;
        if (event.angleDelta.y === 0 && event.angleDelta.x === 0) return;
        wheelCooldownTimer.restart();
        const forward = event.angleDelta.y < 0 || event.angleDelta.x > 0;
        root.slidePage(forward ? 1 : -1);
    }

    function handleKey(event) {
        switch (event.key) {
        case Qt.Key_Left: root.moveColumn(-1); break;
        case Qt.Key_Right: root.moveColumn(1); break;
        case Qt.Key_Up: root.moveRow(-1); break;
        case Qt.Key_Down: root.moveRow(1); break;
        case Qt.Key_PageUp: root.slidePage(-1); break;
        case Qt.Key_PageDown: root.slidePage(1); break;
        case Qt.Key_Return:
        case Qt.Key_Enter: root.launchIndex(root.selectedIndex); break;
        case Qt.Key_Escape: root.closeRequested(); break;
        default:
            event.accepted = false;
            return;
        }
        event.accepted = true;
    }

    Component.onCompleted: Qt.callLater(function () {
        searchField.forceActiveFocus();
    })

    onAppsChanged: root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.apps.length - 1))

    Connections {
        target: GlobalStates
        function onAppGridOpenChanged() {
            if (GlobalStates.appGridOpen) root.reset();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: root.constants.edgePaddingHorizontal
        anchors.rightMargin: root.constants.edgePaddingHorizontal
        anchors.topMargin: root.constants.edgePaddingVertical
        anchors.bottomMargin: root.constants.edgePaddingVertical
        spacing: root.constants.sectionGap

        Item { // Search field
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: root.constants.searchWidth
            implicitHeight: root.constants.searchHeight

            ToolbarTextField {
                id: searchField
                anchors.fill: parent
                leftPadding: root.constants.searchHeight
                placeholderText: Translation.tr("Filter applications…")
                colBackground: Appearance.m3colors.m3surfaceContainerHigh
                onTextChanged: root.selectedIndex = 0
                Keys.onPressed: (event) => root.handleKey(event)
            }

            MaterialSymbol {
                anchors.left: parent.left
                anchors.leftMargin: root.constants.searchIconInset
                anchors.verticalCenter: parent.verticalCenter
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colSubtext
                text: "search"
            }
        }

        Item { // Pager
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: pager
                anchors.fill: parent
                orientation: ListView.Horizontal
                clip: true
                model: root.pageCount
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: root.constants.slideDuration
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: root.currentPage

                onMovementEnded: root.pageReached(Math.round(pager.contentX / pager.width))

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => root.slideForWheel(event)
                }

                Timer {
                    id: wheelCooldownTimer
                    interval: root.constants.wheelCooldown
                }

                delegate: Item {
                    id: pageItem
                    required property int index
                    readonly property int firstIndex: root.pageStart(index)

                    width: pager.width
                    height: pager.height

                    MouseArea { // Empty space closes
                        anchors.fill: parent
                        onClicked: root.closeRequested()
                    }

                    Grid {
                        columns: root.constants.columns

                        Repeater {
                            model: root.apps.slice(pageItem.firstIndex, pageItem.firstIndex + root.pageSize)

                            delegate: AppGridTile {
                                required property var modelData
                                required property int index

                                width: pageItem.width / root.constants.columns
                                height: pageItem.height / root.constants.rows
                                entry: modelData
                                selected: root.selectedIndex === pageItem.firstIndex + index
                                onActivated: root.launchIndex(pageItem.firstIndex + index)
                            }
                        }
                    }
                }
            }

            StyledText {
                anchors.centerIn: parent
                visible: root.apps.length === 0
                text: Translation.tr("No apps found")
                font.pixelSize: Appearance.font.pixelSize.larger
                color: root.constants.tileTextColor
            }
        }

        Row { // Page dots
            Layout.alignment: Qt.AlignHCenter
            visible: root.pageCount > 1
            spacing: root.constants.dotGap

            Repeater {
                model: root.pageCount

                delegate: Rectangle {
                    id: dot
                    required property int index

                    width: root.constants.dotSize
                    height: root.constants.dotSize
                    radius: width / 2
                    color: dot.index === root.currentPage ? root.constants.tileTextColor : root.constants.inactiveDotColor

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -root.constants.dotGap / 2
                        onClicked: root.goToPage(dot.index)
                    }
                }
            }
        }
    }
}
