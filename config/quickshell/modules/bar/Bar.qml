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

    // scroll: separuh atas volume, separuh bawah kecerahan
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property int acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y;
            if (Math.abs(acc) < 120) return;
            const step = acc > 0 ? 1 : -1;
            acc = 0;
            if (wheel.y < height / 2) Sys.changeVolume(step);
            else Sys.setLight(Sys.light / 100 + step * 0.05);
        }
    }

    Column {
        id: top
        anchors { top: parent.top; topMargin: 16; horizontalCenter: parent.horizontalCenter }
        spacing: 12
        IconButton {
            anchors.horizontalCenter: parent.horizontalCenter
            tone: Theme.accent
            onClicked: Shell.launcher("")
            Logo { anchors.centerIn: parent; size: 19 }
        }
        Loader { source: Config.s.pacman ? "Workspaces.qml" : "Numbers.qml" }
    }

    ActiveWindow {
        visible: Config.s.showTitle
        readonly property real room: bottom.y - (top.y + top.height)
        maxHeight: room - 24
        anchors.horizontalCenter: parent.horizontalCenter
        y: top.y + top.height + (room - height) / 2
    }

    Column {
        id: bottom
        anchors { bottom: parent.bottom; bottomMargin: 16; horizontalCenter: parent.horizontalCenter }
        spacing: 12

        Extras {}

        Tray { window: root.window }

        // jam
        Item {
            implicitWidth: Theme.barInner
            implicitHeight: clockCol.implicitHeight + 8
            Column {
                id: clockCol
                anchors.centerIn: parent
                spacing: 4
                Icon { visible: Config.s.clockIcon; anchors.horizontalCenter: parent.horizontalCenter; text: "calendar_month"; color: Theme.accent }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Sys.hours(clock.date) + "\n" + Qt.formatDateTime(clock.date, "mm")
                    lineHeight: 0.92
                    color: Theme.accent
                    bold: true; font { pixelSize: Theme.px(14) }
                }
            }
            StateLayer { radius: width / 2; tint: Theme.accent; onClicked: Shell.toggle("dashboard") }
        }

        // status
        Rectangle {
            implicitWidth: Theme.barInner
            implicitHeight: icons.implicitHeight + 16
            radius: width / 2
            color: Theme.card
            Behavior on color { CAnim {} }
            Column {
                id: icons
                anchors.centerIn: parent
                StatusButton {
                    id: bell
                    anchors.horizontalCenter: parent.horizontalCenter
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
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: ""
                    VolumeIcon { anchors.centerIn: parent; level: Sys.volume / 100; muted: Sys.muted }
                    onClicked: mouse => mouse.button === Qt.RightButton ? Sys.toggleMute() : open("audio")
                }
                StatusButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: Sys.netIcon
                    tone: Sys.net === "" ? Theme.critical : (Sys.vpn ? Theme.accent : Theme.variant)
                    onClicked: open("network")
                }
                StatusButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: Sys.btIcon
                    tone: Sys.btUsed ? Theme.accent : Theme.variant
                    onClicked: open("bluetooth")
                }
                StatusButton {
                    visible: Sys.hasBattery
                    icon: ""
                    Battery { anchors.centerIn: parent; upright: true }
                    onClicked: open("battery")
                }
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            IconButton {
                icon: "settings"; tone: Shell.settings ? Theme.accent : Theme.variant
                onClicked: Shell.settings = !Shell.settings
            }
            IconButton {
                icon: "power_settings_new"; size: 20; tone: Theme.critical
                onClicked: Shell.toggle("session")
            }
        }
    }
}
