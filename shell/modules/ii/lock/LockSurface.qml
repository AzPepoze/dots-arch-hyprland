import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.common.panels.lock

MouseArea {
    id: root

    // ============================
    // Config
    // ============================
    readonly property real batteryShowBelow: 0.3
    readonly property real wallpaperBlurWhileTyping: 1.0
    readonly property real clockIdleSize: Math.min(width * 0.24, 260)
    readonly property real clockTypingSize: Math.min(width * 0.14, 150)
    readonly property real edgeMargin: Math.round(width * 0.06)
    readonly property real inputWidth: Math.min(460, width * 0.88)
    readonly property int springDuration: 900
    readonly property real springOvershoot: 1.3
    readonly property var videoExtensions: [".mp4", ".webm", ".mkv", ".avi", ".mov"]

    // ============================
    // State
    // ============================
    required property LockContext context
    property bool active: false
    property bool ctrlHeld: false
    property real inputShake: 0
    property bool entered: false
    readonly property bool leaving: context.leaving
    readonly property bool typing: context.currentText.length > 0 && !leaving
    readonly property bool idleShown: entered && !typing && !leaving
    readonly property MprisPlayer activePlayer: findPreferredPlayer()
    readonly property bool showBattery: Battery.available && (Battery.isCharging || Battery.percentage < batteryShowBelow)
    readonly property string wallpaperSource: pickWallpaper()
    // Set by the lock screen frame; the window lookup covers the preview.
    property var lockScreen: QsWindow.window?.screen ?? null
    readonly property string screenName: lockScreen?.name ?? ""
    property bool capturing: false
    property bool frameReady: false
    readonly property bool hasFrame: liveWallpaper && frameReady && frameCapture.hasContent
    readonly property bool liveWallpaper: hasLiveWallpaper()

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton

    // Waits one frame so the start state is drawn before the intro plays.
    Timer {
        id: enterTimer
        interval: 30
        onTriggered: root.entered = true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Fresh frame on every typing start: hide the lock's own pieces, grab the
    // live wallpaper, then show them again while the blurred frame fades in.
    onTypingChanged: {
        if (root.typing && root.liveWallpaper && root.lockScreen)
            root.recaptureFrame();
    }

    Timer {
        id: captureTimer
        interval: 40
        onTriggered: {
            frameCapture.captureFrame();
            showAfterCaptureTimer.start();
        }
    }

    Timer {
        id: showAfterCaptureTimer
        interval: 60
        onTriggered: {
            root.capturing = false;
            root.frameReady = true;
        }
    }

    // ============================
    // Helpers
    // ============================
    function recaptureFrame() {
        root.frameReady = false;
        root.capturing = true;
        captureTimer.restart();
    }

    function findPreferredPlayer() {
        const preferred = Config.options.bar.media.preferredPlayer.trim().toLowerCase();
        if (preferred.length === 0)
            return MprisController.activePlayer;
        const _ = MprisController.players.count;
        for (const player of MprisController.players) {
            const identity = (player.identity ?? "").toLowerCase();
            const desktopEntry = (player.desktopEntry ?? "").toLowerCase();
            if (identity.includes(preferred) || desktopEntry.includes(preferred))
                return player;
        }
        return MprisController.activePlayer;
    }

    function isVideo(path) {
        const lower = path.toLowerCase();
        return root.videoExtensions.some(extension => lower.endsWith(extension));
    }

    function pickWallpaper() {
        const lockWall = Config.options.background.lockWall;
        const path = lockWall !== "" ? lockWall : Config.options.background.wallpaperPath;
        if (isVideo(path))
            return Config.options.background.thumbnailPath;
        return path;
    }

    function hasLiveWallpaper() {
        if (root.screenName !== "")
            return HyprlandData.hasLinuxWallpaperEngineOn(root.screenName);
        return Quickshell.screens.some(screen => HyprlandData.hasLinuxWallpaperEngineOn(screen.name));
    }

    function forceFieldFocus() {
        passwordBox.forceActiveFocus();
    }

    function markTyping() {
        root.context.resetClearTimer();
    }

    function isPrintableKey(event) {
        const hasText = event.text.length > 0 && event.text.charCodeAt(0) >= 32;
        const hasShortcutModifier = (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) !== 0;
        return hasText && !hasShortcutModifier;
    }

    // ============================
    // Focus and keys
    // ============================
    Connections {
        target: root.context
        function onShouldReFocus() {
            root.forceFieldFocus();
        }
    }

    onPressed: root.forceFieldFocus()
    onPositionChanged: root.forceFieldFocus()
    Component.onCompleted: {
        root.forceFieldFocus();
        enterTimer.start();
    }

    // Keys reach here only when the field lost focus: hand them to the field.
    Keys.onPressed: event => {
        root.markTyping();
        if (event.key === Qt.Key_Control)
            root.ctrlHeld = true;
        if (event.key === Qt.Key_Escape)
            root.context.currentText = "";
        if (root.isPrintableKey(event))
            root.context.currentText += event.text;
        root.forceFieldFocus();
        passwordBox.cursorPosition = passwordBox.text.length;
    }
    Keys.onReleased: event => {
        if (event.key === Qt.Key_Control)
            root.ctrlHeld = false;
        root.forceFieldFocus();
    }

    // ============================
    // Wallpaper
    // ============================
    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: root.width
        sourceSize.height: root.height
        visible: false
    }

    MultiEffect {
        id: wallpaperEffect
        visible: !root.capturing
        anchors.fill: parent
        source: wallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 100
        blur: wallpaperBlur()
        scale: wallpaperScale()
        opacity: wallpaperOpacity()
        Behavior on blur { NumberAnimation { duration: 800; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 1100; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InCubic } }

        // linux-wallpaperengine shows through the see-through lock surface;
        // the still wallpaper only fades in to give the typing view its blur.
        function wallpaperOpacity() {
            if (root.leaving)
                return 0;
            if (root.liveWallpaper && (!root.typing || root.hasFrame))
                return 0;
            return 1;
        }

        function wallpaperBlur() {
            if (!root.entered || root.typing)
                return root.wallpaperBlurWhileTyping;
            return 0;
        }

        function wallpaperScale() {
            if (root.leaving)
                return 1.25;
            if (!root.entered)
                return 1.2;
            return 1;
        }
    }

    // ============================
    // Live wallpaper frame
    // ============================
    Item {
        id: frameHolder
        anchors.fill: parent
        visible: false
        layer.enabled: true

        ScreencopyView {
            id: frameCapture
            anchors.fill: parent
            captureSource: root.liveWallpaper ? root.lockScreen : null
            live: false
        }
    }

    // Enlarged copy sits behind only to fill the see-through fringe the blur
    // leaves at the edges; the true-size copy on top keeps the picture unzoomed.
    FrameBlur {
        id: frameEdgeFill
        scale: 1.1
    }

    FrameBlur {
        id: frameEffect
        scale: 1
    }

    RadialGradient {
        id: edgeShade
        visible: !root.capturing
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.45; color: "transparent" }
            GradientStop { position: 1.0; color: ColorUtils.transparentize(Appearance.m3colors.m3shadow, 0.45) }
        }
    }

    // ============================
    // Clock
    // ============================
    ClockStack {
        id: idleClock
        visible: !root.capturing
        readonly property real shownX: root.edgeMargin
        readonly property real hiddenX: -width - 80
        digitSize: root.clockIdleSize
        alignLeft: true
        x: root.idleShown ? shownX : hiddenX
        y: root.height - root.height * 0.09 - height
        opacity: root.idleShown ? 1 : 0
        Behavior on x { NumberAnimation { duration: 900; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 450 } }
    }

    ClockStack {
        id: typingClock
        visible: !root.capturing
        readonly property real shownY: root.height * 0.42 - height - 40
        readonly property real hiddenY: shownY + 80
        digitSize: root.clockTypingSize
        alignLeft: false
        x: (root.width - width) / 2
        y: typingY()
        opacity: root.typing ? 1 : 0
        scale: root.leaving ? 1.4 : 1
        Behavior on y { NumberAnimation { duration: 700; easing.type: Easing.OutExpo } }
        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.InCubic } }

        function typingY() {
            if (root.leaving)
                return shownY - 120;
            if (root.typing)
                return shownY;
            return hiddenY;
        }
        Behavior on opacity { NumberAnimation { duration: 450 } }
    }

    // ============================
    // Chips: song and battery
    // ============================
    Row {
        id: chips
        visible: !root.capturing
        spacing: 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        x: root.idleShown ? root.width - width - root.edgeMargin : root.width + 40
        opacity: root.idleShown ? 1 : 0
        Behavior on x { NumberAnimation { duration: 1000; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 400 } }

        GlassPill {
            visible: root.activePlayer !== null && Config.options.lock.showMedia
            SongChip {}
        }
        GlassPill {
            visible: root.showBattery
            BatteryChip {}
        }
    }

    // ============================
    // Password input
    // ============================
    Item {
        id: inputArea
        visible: !root.capturing
        width: root.inputWidth
        height: 58
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.inputShake
        y: root.height * 0.5 + (root.typing ? 0 : 40) + (root.leaving ? 140 : 0)
        opacity: root.typing ? 1 : 0
        scale: root.typing ? 1 : 0.85
        Behavior on y { SpringNumber {} }
        Behavior on scale { SpringNumber {} }
        Behavior on opacity { NumberAnimation { duration: 350 } }

        GlassPill {
            anchors.fill: parent
            radius: 20

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                LayoutChip {}

                MaterialSymbol {
                    visible: root.context.fingerprintsConfigured
                    fill: 1
                    text: "fingerprint"
                    iconSize: Appearance.font.pixelSize.huge
                    color: Appearance.colors.colOnSurfaceVariant
                }

                PasswordField {
                    id: passwordBox
                    Layout.fillWidth: true
                }

                ConfirmButton {}
            }
        }
    }

    SequentialAnimation {
        id: wrongPasswordShake
        NumberAnimation { target: root; property: "inputShake"; to: -14; duration: 50 }
        NumberAnimation { target: root; property: "inputShake"; to: 14; duration: 50 }
        NumberAnimation { target: root; property: "inputShake"; to: -8; duration: 45 }
        NumberAnimation { target: root; property: "inputShake"; to: 8; duration: 45 }
        NumberAnimation { target: root; property: "inputShake"; to: 0; duration: 40 }
    }
    Connections {
        target: GlobalStates
        function onScreenUnlockFailedChanged() {
            if (GlobalStates.screenUnlockFailed)
                wrongPasswordShake.restart();
        }
    }

    // ============================
    // Components
    // ============================
    component FrameBlur: MultiEffect {
        anchors.fill: parent
        source: frameHolder
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 100
        blur: 1.0
        visible: !root.capturing
        opacity: root.hasFrame && root.typing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    }

    component SpringNumber: NumberAnimation {
        duration: root.springDuration
        easing.type: Easing.OutBack
        easing.overshoot: root.springOvershoot
    }

    component ClockStack: Item {
        id: stack
        required property real digitSize
        required property bool alignLeft
        width: stackColumn.implicitWidth
        height: stackColumn.implicitHeight

        RadialGradient {
            width: stack.width * 1.8
            height: stack.height * 1.5
            anchors.centerIn: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: ColorUtils.transparentize(Appearance.m3colors.m3shadow, 0.55) }
                GradientStop { position: 0.5; color: "transparent" }
            }
        }

        Column {
            id: stackColumn
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Appearance.m3colors.m3shadow
                shadowOpacity: 0.95
                shadowBlur: 1.0
                blurMax: 48
                shadowVerticalOffset: 3
            }

            DigitPair {
                anchors.horizontalCenter: stack.alignLeft ? undefined : parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "hh")
                pixelSize: stack.digitSize
                outlined: false
            }
            DigitPair {
                anchors.horizontalCenter: stack.alignLeft ? undefined : parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "mm")
                pixelSize: stack.digitSize
                outlined: true
            }
            StyledText {
                anchors.horizontalCenter: stack.alignLeft ? undefined : parent.horizontalCenter
                topPadding: 14
                text: Qt.locale().toString(clock.date, "dddd d MMMM").toUpperCase()
                color: Appearance.m3colors.m3onPrimaryContainer
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                font.letterSpacing: 4
            }
        }
    }

    component RollingDigit: Item {
        id: digit
        required property string digitText
        required property real pixelSize
        required property bool outlined
        property string shownText: digitText
        property string leavingText: ""
        property real progress: 1
        width: pixelSize * 0.6
        height: pixelSize * 0.9
        clip: true

        onDigitTextChanged: {
            leavingText = shownText;
            shownText = digitText;
            rollAnimation.restart();
        }

        NumberAnimation {
            id: rollAnimation
            target: digit
            property: "progress"
            from: 0
            to: 1
            duration: 700
            easing.type: Easing.OutBack
            easing.overshoot: 1.1
        }

        DigitText {
            text: digit.leavingText
            pixelSize: digit.pixelSize
            outlined: digit.outlined
            y: -digit.height * digit.progress
            opacity: 1 - digit.progress
        }
        DigitText {
            text: digit.shownText
            pixelSize: digit.pixelSize
            outlined: digit.outlined
            y: digit.height * (1 - digit.progress)
            opacity: digit.progress
        }
    }

    component DigitText: Text {
        required property real pixelSize
        required property bool outlined
        width: parent.width
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Config.options.background.widgets.clock.digital.font.family
        font.pixelSize: pixelSize
        font.weight: 800
        color: outlined ? Appearance.m3colors.m3primary : Appearance.m3colors.m3onPrimaryContainer
    }

    component DigitPair: Row {
        id: pair
        required property string text
        required property real pixelSize
        required property bool outlined
        RollingDigit {
            digitText: pair.text.charAt(0)
            pixelSize: pair.pixelSize
            outlined: pair.outlined
        }
        RollingDigit {
            digitText: pair.text.charAt(1)
            pixelSize: pair.pixelSize
            outlined: pair.outlined
        }
    }

    component GlassPill: Rectangle {
        default property alias content: pillContent.data
        implicitWidth: pillContent.childrenRect.width
        implicitHeight: pillContent.childrenRect.height
        radius: Appearance.rounding.full
        color: ColorUtils.transparentize(Appearance.m3colors.m3surfaceContainer, 0.45)
        border.width: 1
        border.color: ColorUtils.transparentize(Appearance.m3colors.m3primary, 0.75)
        Item {
            id: pillContent
            anchors.fill: parent
        }
    }

    component SongChip: RowLayout {
        readonly property bool playing: root.activePlayer?.playbackState === MprisPlaybackState.Playing
        readonly property string artUrl: root.activePlayer?.trackArtUrl ?? ""
        spacing: 12
        height: 64

        Rectangle {
            id: art
            Layout.leftMargin: 10
            implicitWidth: 44
            implicitHeight: 44
            radius: width / 2
            color: Appearance.colors.colPrimaryContainer
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle { width: art.width; height: art.height; radius: art.radius }
            }
            StyledImage {
                anchors.fill: parent
                source: parent.parent.artUrl.startsWith("/") ? "file://" + parent.parent.artUrl : parent.parent.artUrl
                fillMode: Image.PreserveAspectCrop
                visible: parent.parent.artUrl !== ""
            }
            RotationAnimation on rotation {
                running: art.parent.playing
                from: 0
                to: 360
                duration: 8000
                loops: Animation.Infinite
            }
        }

        Column {
            StyledText {
                text: StringUtils.cleanMusicTitle(root.activePlayer?.trackTitle) || ""
                width: Math.min(implicitWidth, 200)
                elide: Text.ElideRight
                font.weight: Font.Medium
                color: Appearance.m3colors.m3onSurface
            }
            StyledText {
                text: root.activePlayer?.trackArtist ?? ""
                width: Math.min(implicitWidth, 200)
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.m3colors.m3primary
            }
        }

        Row {
            Layout.rightMargin: 20
            height: 18
            spacing: 3
            Repeater {
                model: 4
                EqBar {
                    required property int index
                    phase: index * 230
                    playing: art.parent.playing
                }
            }
        }
    }

    component EqBar: Rectangle {
        id: bar
        required property int phase
        required property bool playing
        width: 3
        height: 4
        y: 18 - height
        radius: 2
        color: Appearance.m3colors.m3primary
        SequentialAnimation on height {
            running: bar.playing
            loops: Animation.Infinite
            PauseAnimation { duration: bar.phase }
            NumberAnimation { to: 18; duration: 450; easing.type: Easing.InOutSine }
            NumberAnimation { to: 4; duration: 450; easing.type: Easing.InOutSine }
        }
    }

    component BatteryChip: Row {
        spacing: 6
        height: 64
        leftPadding: 18
        rightPadding: 18
        readonly property color tone: (Battery.isLow && !Battery.isCharging) ? Appearance.colors.colError : Appearance.m3colors.m3onSurface
        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            fill: 1
            text: Battery.isCharging ? "bolt" : "battery_android_full"
            iconSize: Appearance.font.pixelSize.huge
            color: parent.tone
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(Battery.percentage * 100) + "%"
            color: parent.tone
        }
    }

    component LayoutChip: Rectangle {
        implicitWidth: Math.max(44, layoutText.implicitWidth + 24)
        implicitHeight: 30
        radius: height / 2
        color: Appearance.m3colors.m3primaryContainer
        StyledText {
            id: layoutText
            anchors.centerIn: parent
            text: HyprlandXkb.currentLayoutCode.toUpperCase()
            animateChange: true
            font.weight: Font.Bold
            font.letterSpacing: 1.5
            color: Appearance.m3colors.m3onPrimaryContainer
        }
    }

    component PasswordField: ToolbarTextField {
        id: field
        property bool materialShapeChars: Config.options.lock.materialShapeChars
        focus: true
        clip: true
        colBackground: "transparent"
        horizontalAlignment: TextInput.AlignHCenter
        placeholderText: GlobalStates.screenUnlockFailed ? Translation.tr("Incorrect password") : ""
        font.pixelSize: Appearance.font.pixelSize.small
        color: ColorUtils.transparentize(Appearance.colors.colOnLayer1, materialShapeChars ? 1 : 0)
        selectedTextColor: materialShapeChars ? "transparent" : Appearance.colors.colOnSecondaryContainer
        selectionColor: materialShapeChars ? "transparent" : Appearance.colors.colSecondaryContainer
        enabled: !root.context.unlockInProgress
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData

        onTextChanged: root.context.currentText = text
        onAccepted: root.context.tryUnlock(root.ctrlHeld)
        Keys.onPressed: event => {
            root.markTyping();
            if (event.key === Qt.Key_Control)
                root.ctrlHeld = true;
            if (event.key === Qt.Key_Escape)
                root.context.currentText = "";
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Control)
                root.ctrlHeld = false;
        }
        Connections {
            target: root.context
            function onCurrentTextChanged() {
                field.text = root.context.currentText;
            }
        }

        Loader {
            active: field.materialShapeChars
            anchors.centerIn: parent
            width: Math.min(item ? item.contentWidth : 0, field.width - field.padding * 2)
            height: parent.height
            sourceComponent: PasswordChars {
                length: root.context.currentText.length
                selectionStart: field.selectionStart
                selectionEnd: field.selectionEnd
                cursorPosition: field.cursorPosition
            }
        }
    }

    component ConfirmButton: Rectangle {
        id: confirm
        implicitWidth: 42
        implicitHeight: 42
        radius: width / 2
        color: Appearance.m3colors.m3primary
        scale: confirmMouse.containsMouse ? 1.1 : 1
        rotation: confirmMouse.containsMouse ? -8 : 0
        Behavior on scale { SpringNumber { duration: 300 } }
        Behavior on rotation { SpringNumber { duration: 300 } }

        MaterialSymbol {
            anchors.centerIn: parent
            iconSize: 22
            color: Appearance.m3colors.m3onPrimary
            text: {
                if (root.context.targetAction === LockContext.ActionEnum.Poweroff)
                    return "power_settings_new";
                if (root.context.targetAction === LockContext.ActionEnum.Reboot)
                    return "restart_alt";
                return root.ctrlHeld ? "coffee" : "arrow_right_alt";
            }
        }
        MouseArea {
            id: confirmMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.context.unlockInProgress
            onClicked: root.context.tryUnlock(root.ctrlHeld)
        }
    }
}
