pragma Singleton

import qs.services
import qs.modules.common
import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
    id: root

    readonly property var kinds: [UPowerDeviceType.Mouse, UPowerDeviceType.Keyboard, UPowerDeviceType.Headset,
        UPowerDeviceType.Headphones, UPowerDeviceType.GamingInput, UPowerDeviceType.Touchpad,
        UPowerDeviceType.Tablet, UPowerDeviceType.Phone]

    readonly property var devices: UPower.devices.values.filter(dev => dev.isPresent && root.kinds.includes(dev.type))

    function isDraining(dev) {
        return dev.state !== UPowerDeviceState.Charging && dev.state !== UPowerDeviceState.FullyCharged
    }

    function isLow(dev) {
        return dev.percentage > 0 && dev.percentage <= Config.options.battery.peripheralLow / 100 && root.isDraining(dev)
    }

    function isCritical(dev) {
        return dev.percentage > 0 && dev.percentage <= Config.options.battery.peripheralCritical / 100 && root.isDraining(dev)
    }

    readonly property var lowDevices: root.devices.filter(dev => root.isLow(dev))

    readonly property var stickyKinds: [UPowerDeviceType.Headset, UPowerDeviceType.Headphones]

    function lowTitle(name) {
        return Translation.tr("%1 battery low").arg(name)
    }

    function closeLowNotification(name) {
        const title = root.lowTitle(name)
        const ids = Notifications.list
            .filter(notif => notif.appName === "Shell" && notif.summary === title)
            .map(notif => notif.notificationId)
        if (ids.length > 0) Notifications.discardNotifications(ids)
    }

    Instantiator {
        model: ScriptModel {
            values: root.devices
            objectProp: "nativePath"
        }
        delegate: QtObject {
            id: tracker
            required property var modelData
            readonly property string name: modelData.model || Translation.tr("Device")
            readonly property bool low: root.isLow(modelData)
            readonly property bool critical: root.isCritical(modelData)
            readonly property bool sticky: root.stickyKinds.includes(modelData.type)
            property int seenConnections: BluetoothStatus.activeDeviceCount

            // Sticky (headphones): no timeout, stays until closed by hand, charged, or another device connects
            function notifyLow() {
                const args = [
                    "notify-send",
                    root.lowTitle(tracker.name),
                    Translation.tr("%1% remaining").arg(Math.round(modelData.percentage * 100)),
                    "-a", "Shell",
                ];
                if (tracker.sticky) args.push("-t", "0");
                else args.push("--hint=int:transient:1");
                Quickshell.execDetached(args);
            }

            onLowChanged: {
                if (!low && tracker.sticky) root.closeLowNotification(tracker.name);
                if (!low || critical || !Config.options.battery.peripheralNotify) return;
                tracker.notifyLow();
            }

            Component.onDestruction: {
                if (tracker.sticky) root.closeLowNotification(tracker.name);
            }

            readonly property Connections bluetoothWatch: Connections {
                target: BluetoothStatus
                function onActiveDeviceCountChanged() {
                    const count = BluetoothStatus.activeDeviceCount;
                    if (tracker.sticky && count > tracker.seenConnections) root.closeLowNotification(tracker.name);
                    tracker.seenConnections = count;
                }
            }

            onCriticalChanged: {
                if (!critical || !Config.options.battery.peripheralNotify) return;
                Quickshell.execDetached([
                    "notify-send",
                    Translation.tr("%1 battery critically low").arg(tracker.name),
                    Translation.tr("%1% remaining, please charge it").arg(Math.round(modelData.percentage * 100)),
                    "-u", "critical",
                    "-a", "Shell",
                    "--hint=int:transient:1",
                ]);
            }
        }
    }
}
