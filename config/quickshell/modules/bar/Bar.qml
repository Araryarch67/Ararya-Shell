import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.services

// Urutan dan ukuran mengikuti bar caelestia-shell (GPL-3.0):
// logo, workspace, jendela aktif, tray, jam, status, daya
Item {
    id: root
    required property var window
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // scroll: separuh pertama volume, separuh kedua kecerahan
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property int acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y;
            if (Math.abs(acc) < 120) return;
            const step = acc > 0 ? 1 : -1;
            acc = 0;
            if (Theme.flat ? wheel.x < width / 2 : wheel.y < height / 2) Sys.changeVolume(step);
            else Sys.setLight(Sys.light / 100 + step * 0.05);
        }
    }

    Strip {
        id: top
        x: Theme.flat ? 16 : (parent.width - width) / 2; y: Theme.flat ? (parent.height - height) / 2 : 16
        spacing: 12
        IconButton {
            tone: Theme.accent
            onClicked: Shell.launcher("")
            Logo { anchors.centerIn: parent; size: 19 }
        }
        Turned { Loader { source: Config.s.pacman ? "Workspaces.qml" : "Numbers.qml" } }
    }

    Turned {
        id: title
        visible: Config.s.showTitle
        readonly property real start: Theme.flat ? top.x + top.width : top.y + top.height
        readonly property real room: (Theme.flat ? bottom.x : bottom.y) - start
        x: Theme.flat ? start + (room - width) / 2 : (parent.width - width) / 2
        y: Theme.flat ? (parent.height - height) / 2 : start + (room - height) / 2
        ActiveWindow { maxHeight: Math.min(title.room - 24, Theme.flat ? 620 : 9999) }
    }

    Strip {
        id: bottom
        x: Theme.flat ? parent.width - width - 16 : (parent.width - width) / 2; y: Theme.flat ? (parent.height - height) / 2 : parent.height - height - 16
        spacing: 12

        Extras {}

        Tray { window: root.window }

        // jam
        Item {
            implicitWidth: Theme.flat ? clockCol.implicitWidth + 20 : Theme.barInner
            implicitHeight: Theme.flat ? Theme.barInner : clockCol.implicitHeight + 8
            Strip {
                id: clockCol
                anchors.centerIn: parent
                spacing: Theme.flat ? 7 : 4
                Icon { visible: Config.s.clockIcon; text: "calendar_month"; color: Theme.accent }
                Label {
                    text: Sys.hours(clock.date) + (Theme.flat ? ":" : "\n") + Qt.formatDateTime(clock.date, "mm")
                    lineHeight: 0.92
                    color: Theme.accent
                    bold: true; font { pixelSize: Theme.px(14) }
                }
            }
            StateLayer { radius: Math.min(width, height) / 2; tint: Theme.accent; onClicked: Shell.toggle("dashboard") }
        }

        // status
        Rectangle {
            implicitWidth: Theme.flat ? icons.implicitWidth + 16 : Theme.barInner
            implicitHeight: Theme.flat ? Theme.barInner : icons.implicitHeight + 16
            radius: Theme.barInner / 2
            color: Theme.card
            Behavior on color { CAnim {} }
            Strip {
                id: icons
                anchors.centerIn: parent
                StatusButton {
                    id: bell
                    icon: Notifs.dnd ? "notifications_off" : "notifications"
                    tone: Shell.open === "notifs" ? Theme.accent : Notifs.dnd ? Theme.dim : Theme.variant
                    onClicked: mouse => mouse.button === Qt.RightButton ? Notifs.quiet(Notifs.dnd ? 0 : -1) : Shell.toggle("notifs")
                    transformOrigin: Item.Top
                    SequentialAnimation {
                        id: ring
                        NumberAnimation { target: bell; property: "rotation"; to: 16; duration: 90 * Config.speed }
                        NumberAnimation { target: bell; property: "rotation"; to: -13; duration: 130 * Config.speed }
                        NumberAnimation { target: bell; property: "rotation"; to: 8; duration: 120 * Config.speed }
                        NumberAnimation { target: bell; property: "rotation"; to: 0; duration: 160 * Config.speed; easing.type: Easing.OutCubic }
                    }
                    Connections { target: Notifs; property int had: 0; function onUnreadChanged() { if (Notifs.unread > had && !Notifs.dnd) ring.restart(); had = Notifs.unread; } }
                    Rectangle {
                        readonly property bool on: Notifs.unread > 0
                        x: parent.width - width + 1; y: 0
                        width: Math.max(15, news.implicitWidth + 7); height: 15; radius: 7.5; color: Theme.accent
                        scale: on ? 1 : 0; visible: scale > 0.01
                        Behavior on scale { Anim { type: Anim.FastSpatial } }
                        Label { id: news; anchors.centerIn: parent; text: Math.min(99, Notifs.unread); bold: true; color: Theme.accentText; font.pixelSize: Theme.px(9) }
                    }
                }
                StatusButton {
                    icon: ""
                    VolumeIcon { anchors.centerIn: parent; level: Sys.volume / 100; muted: Sys.muted }
                    panel: "audio"
                    onClicked: mouse => mouse.button === Qt.RightButton ? Sys.toggleMute() : open("audio")
                }
                StatusButton {
                    icon: Sys.netIcon
                    tone: Sys.net === "" ? Theme.critical : (Sys.vpn ? Theme.accent : Theme.variant)
                    panel: "network"
                    onClicked: open("network")
                }
                StatusButton {
                    icon: Sys.btIcon
                    tone: Sys.btUsed ? Theme.accent : Theme.variant
                    panel: "bluetooth"
                    onClicked: open("bluetooth")
                }
                StatusButton {
                    visible: Sys.hasBattery
                    icon: ""
                    Battery { anchors.centerIn: parent; upright: true }
                    panel: "battery"
                    onClicked: open("battery")
                }
            }
        }

        IconButton {
            icon: "power_settings_new"; size: 20; tone: Theme.critical
            onClicked: Shell.toggle("session")
        }
    }
}
