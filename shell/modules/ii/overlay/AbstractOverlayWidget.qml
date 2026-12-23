import QtQuick
import qs.modules.common

/*
 * Abstract widget for an overlay. Doesn't contain any visuals.
 */
MouseArea {
    id: root
    property alias animateXPos: xBehavior.enabled
    property alias animateYPos: yBehavior.enabled
    property bool draggable: true

    property bool pinned: false // Whether to stay visible when the overlay is dismissed
    property bool clickthrough: true // When pinned, whether to allow clicks go through

    acceptedButtons: Qt.LeftButton | Qt.RightButton

    function center() {
        root.x = (root.parent.width - root.width) / 2
        root.y = (root.parent.height - root.height) / 2
    }

    Behavior on x {
        id: xBehavior
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }
    Behavior on y {
        id: yBehavior
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }
}
