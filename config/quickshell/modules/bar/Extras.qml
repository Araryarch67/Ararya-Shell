import QtQuick
import qs.config
import qs.components
import qs.services

// Things that only show up when there is something to tell: a recording, a machine, updates
Strip {
    id: root
    spacing: 8
    component Spot: Item {
        id: spot
        property bool on: false
        property real p: on ? 1 : 0
        property real full: 32
        default property alias inner: hold.data
        width: Theme.flat ? full * p : Theme.barInner; height: Theme.flat ? Theme.barInner : full * p; visible: p > 0.01
        Behavior on p { Anim {} }
        Item { id: hold; anchors.centerIn: parent; width: Theme.flat ? spot.full : parent.width; height: Theme.flat ? parent.height : spot.full; scale: 0.6 + 0.4 * spot.p; opacity: spot.p }
    }
    Spot {
        on: Recorder.on; full: 78
        Rectangle {
            anchors.fill: parent; radius: Theme.barInner / 2; color: Theme.critical
            Rectangle {
                id: lamp
                x: Theme.flat ? 13 : (parent.width - width) / 2; y: Theme.flat ? (parent.height - height) / 2 : 10
                width: 12; height: 12; radius: stop.containsMouse ? 3 : 6; color: Theme.base
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                SequentialAnimation on opacity { running: Recorder.on && !Config.calm; loops: Animation.Infinite; NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine } }
            }
            Label { x: Theme.flat ? 31 : (parent.width - width) / 2; y: Theme.flat ? (parent.height - height) / 2 : parent.height - height - 11; horizontalAlignment: Text.AlignHCenter; text: Theme.flat ? Recorder.clock : Recorder.clock.replace(":", "\n"); lineHeight: 0.92; bold: true; color: Theme.base; font.pixelSize: Theme.px(12) }
            StateLayer { id: stop; tint: Theme.base; onClicked: Recorder.stop() }
        }
    }
    Spot {
        on: Focus.phase !== ""; full: 44
        Ring { anchors.centerIn: parent; width: 38; height: 38; stroke: 3; value: Focus.total ? 1 - Focus.left / Focus.total : 0; tone: Focus.on ? Theme.accent : Theme.variant }
        Label { anchors.centerIn: parent; text: Math.ceil(Focus.left / 60); bold: true; font.pixelSize: Theme.px(12); color: Focus.paused ? Theme.dim : Theme.text }
        StateLayer { radius: Math.min(width, height) / 2; onClicked: { Shell.arcadePage = 0; Shell.arcade = !Shell.arcade; } }
    }
    Spot {
        on: Backup.running; full: 38
        Ring { anchors.centerIn: parent; width: 34; height: 34; stroke: 3; value: Backup.part }
        Icon { anchors.centerIn: parent; text: "backup"; size: 16; color: Theme.accent }
        StateLayer { radius: Math.min(width, height) / 2; onClicked: Shell.backup = !Shell.backup }
    }
    Spot {
        on: Usb.list.length > 0
        StatusButton { anchors.centerIn: parent; icon: Usb.list.length ? Usb.icon(Usb.list[0]) : "usb"; tone: Shell.open === "usb" || Usb.busy ? Theme.accent : Theme.variant; panel: "usb"; onClicked: open("usb") }
    }
    Spot {
        on: Awake.on
        IconButton { anchors.centerIn: parent; icon: "coffee"; size: 19; tone: Theme.accent; onClicked: Awake.on = false }
    }
    Spot {
        on: Emu.running.length > 0
        IconButton { anchors.centerIn: parent; icon: "stadia_controller"; size: 19; tone: Theme.accent; onClicked: Shell.emulator = !Shell.emulator }
    }
    Spot {
        on: Jobs.busy
        IconButton { anchors.centerIn: parent; icon: Jobs.now?.ask ? "help" : "downloading"; size: 19; tone: Theme.accent; onClicked: Shell.updates = !Shell.updates }
    }
    Spot {
        on: Updates.count > 0 || Updates.next !== ""
        IconButton {
            anchors.centerIn: parent; icon: "deployed_code_update"; size: 19; tone: Shell.updates ? Theme.accent : Theme.variant
            onClicked: { Shell.updatesPage = Updates.count ? 0 : 3; Shell.updates = !Shell.updates; }
            Rectangle { x: parent.width - width + 3; y: -2; width: Math.max(15, many.implicitWidth + 7); height: 15; radius: 7.5; color: Theme.accent
                Label { id: many; anchors.centerIn: parent; text: Math.min(99, Updates.count + (Updates.next ? 1 : 0)); bold: true; color: Theme.accentText; font.pixelSize: Theme.px(9) } }
        }
    }
}
