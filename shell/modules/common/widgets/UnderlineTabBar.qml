import qs.modules.common
import qs.modules.common.models
import QtQuick

/**
 * Compact tab bar with an underline that slides to the selected tab.
 * `tabs` is a list of { name, icon, badge }. A tab with an icon shows the icon and has its name as a tooltip.
 * Use with FadingTabStack for the pages.
 */
Item {
    id: root

    required property var tabs
    property int currentIndex: 0
    property real tabSpacing: 18

    readonly property int underlineHeight: 3
    readonly property int underlineGap: 6
    readonly property Item currentTab: repeater.count > 0 ? repeater.itemAt(root.currentIndex) : null

    implicitWidth: tabRow.implicitWidth
    implicitHeight: tabRow.implicitHeight + root.underlineGap + root.underlineHeight

    Row {
        id: tabRow
        spacing: root.tabSpacing

        Repeater {
            id: repeater
            // Counts only: a changed badge must not rebuild the tabs.
            model: root.tabs.length

            delegate: Item {
                id: tab
                required property int index
                readonly property var tabData: root.tabs[tab.index]
                readonly property string icon: tab.tabData.icon ?? ""
                readonly property int badge: tab.tabData.badge ?? 0
                property color tabColor: tab.index === root.currentIndex ? Appearance.colors.colPrimary : Appearance.colors.colSubtext

                implicitWidth: content.implicitWidth
                implicitHeight: content.implicitHeight

                Behavior on tabColor {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }

                Row {
                    id: content
                    spacing: 4

                    MaterialSymbol {
                        visible: tab.icon !== ""
                        text: tab.icon
                        iconSize: 22
                        color: tab.tabColor
                    }
                    StyledText {
                        visible: tab.icon === ""
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: tab.tabColor
                        text: tab.tabData.name
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tab.badge > 0
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: tab.tabColor
                        text: `${tab.badge}`
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    anchors.bottomMargin: -(root.underlineGap + root.underlineHeight)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.currentIndex = tab.index
                }

                StyledToolTip {
                    // MouseArea has containsMouse, not hovered, so the tip needs the extra condition.
                    text: tab.icon === "" ? "" : tab.tabData.name
                    extraVisibleCondition: mouseArea.containsMouse && tab.icon !== ""
                }
            }
        }
    }

    AnimatedTabIndexPair {
        id: leftEdge
        index: root.currentTab?.x ?? 0
    }

    AnimatedTabIndexPair {
        id: rightEdge
        index: (root.currentTab?.x ?? 0) + (root.currentTab?.width ?? 0)
    }

    Rectangle {
        anchors.bottom: parent.bottom
        x: Math.min(leftEdge.idx1, leftEdge.idx2)
        width: Math.max(rightEdge.idx1, rightEdge.idx2) - x
        height: root.underlineHeight
        radius: height / 2
        color: Appearance.colors.colPrimary
    }
}
