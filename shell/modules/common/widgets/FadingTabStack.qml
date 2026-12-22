import qs.modules.common
import QtQuick
import QtQuick.Layouts

/**
 * Tab pages that fade and slide when the tab changes: the old page fades out, then the new one fades in.
 * Bind `targetIndex` to the tab bar. `currentIndex` is the page on screen, so it changes a moment later.
 */
StackLayout {
    id: root

    property int targetIndex: 0
    readonly property int slideDistance: 16
    readonly property int fadeOutDuration: 90
    readonly property int fadeInDuration: 220

    function showTarget() {
        slide.x = root.targetIndex > root.currentIndex ? root.slideDistance : -root.slideDistance;
        root.currentIndex = root.targetIndex;
    }

    Component.onCompleted: {
        root.currentIndex = root.targetIndex;
        root.targetIndexChanged.connect(switchAnimation.restart);
    }

    transform: Translate {
        id: slide
    }

    SequentialAnimation {
        id: switchAnimation

        NumberAnimation {
            target: root
            property: "opacity"
            to: 0
            duration: root.fadeOutDuration
            easing.type: Easing.OutSine
        }
        ScriptAction {
            script: root.showTarget()
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "opacity"
                to: 1
                duration: root.fadeInDuration
                easing.type: Easing.OutSine
            }
            NumberAnimation {
                target: slide
                property: "x"
                to: 0
                duration: root.fadeInDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
            }
        }
    }
}
