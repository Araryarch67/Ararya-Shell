import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Susunan kartu mengikuti Dash di caelestia-shell (GPL-3.0). Kartu cuaca diganti
// baterai, karena cuaca perlu mengirim lokasi ke layanan luar.
Item {
    id: root
    readonly property string mode: Sys.profile.charAt(0).toUpperCase() + Sys.profile.slice(1)
    readonly property int gap: 12
    readonly property int rowOne: 112
    implicitWidth: 275 + gap + 340 + gap + 200
    readonly property int cards: rowOne + gap + calendar.implicitHeight
    implicitHeight: cards + gap + 66
    Quick { y: root.cards + root.gap; width: root.implicitWidth; height: 66 }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Card {
        order: 0
        width: 275; height: root.rowOne
        radius: 42
        Row {
            anchors.centerIn: parent
            spacing: 20
            Battery { visible: Sys.hasBattery; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 38 }
            Rectangle {
                visible: !Sys.hasBattery; anchors.verticalCenter: parent.verticalCenter
                width: 60; height: 60; radius: 22; color: Theme.selected
                Icon { anchors.centerIn: parent; size: 30; color: Theme.selectedText; text: ({ "power saver": "energy_savings_leaf", performance: "speed" })[Sys.profile] ?? "balance" }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Sys.hasBattery ? Sys.battery + "%" : root.mode
                    color: Theme.accent
                    bold: true; font { pixelSize: Theme.px(Sys.hasBattery ? 30 : 20) }
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Sys.hasBattery ? root.mode : "Power mode"
                    font.pixelSize: Theme.px(12)
                }
            }
        }
        StateLayer { onClicked: Sys.nextProfile() }
    }

    Card {
        order: 1
        id: user
        x: 275 + root.gap
        width: 340; height: root.rowOne
        // foto dari ~/.face kalau ada, kalau tidak logo Arch
        ClippingRectangle {
            id: face
            x: 22
            anchors.verticalCenter: parent.verticalCenter
            width: 72; height: 72
            radius: 36
            color: Theme.selected
            Logo { anchors.centerIn: parent; visible: photo.status !== Image.Ready; size: 32 }
            Image {
                id: photo
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.face"
                sourceSize: Qt.size(144, 144)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors { left: face.right; leftMargin: 20; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
            spacing: 3
            Label {
                width: parent.width; elide: Text.ElideRight
                text: Quickshell.env("USER"); bold: true
                font { pixelSize: Theme.px(20); capitalization: Font.Capitalize }
            }
            Label { text: Updates.distro + " Linux, Hyprland"; color: Theme.variant }
            Label { text: "Up " + Sys.uptime; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
    }

    Card {
        order: 2
        y: root.rowOne + root.gap
        width: 110; height: calendar.implicitHeight
        radius: 16
        Column {
            anchors.centerIn: parent
            spacing: -4
            component Big: Label { anchors.horizontalCenter: parent.horizontalCenter; bold: true; font { pixelSize: Theme.px(42) } }
            Big { text: Sys.hours(clock.date) }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "\u2022\u2022\u2022"; color: Theme.accent; font.pixelSize: Theme.px(26) }
            Big { text: Qt.formatDateTime(clock.date, "mm") }
        }
    }

    Calendar {
        id: calendar
        order: 3
        x: 110 + root.gap
        y: root.rowOne + root.gap
        width: 275 + root.gap + 340 - 110 - root.gap * 2 - 104
        today: clock.date
    }

    Card {
        order: 4
        x: calendar.x + calendar.width + root.gap
        y: calendar.y
        width: 104; height: calendar.implicitHeight
        radius: 16
        Column {
            anchors.centerIn: parent
            spacing: 12
            component Res: Ring {
                property string glyph
                width: 72; height: 72
                Behavior on value { Anim {} }
                Icon { anchors.centerIn: parent; text: parent.glyph; size: 24; color: parent.tone }
            }
            Res { value: Sys.cpu; glyph: "memory" }
            Res { value: Sys.ram; glyph: "memory_alt"; tone: Theme.variant }
            Res { value: Sys.disk; glyph: "hard_drive"; tone: Theme.dim }
        }
        StateLayer { onClicked: { Shell.close(); Shell.later(() => Shell.monitoring = true); } }
    }

    Card {
        order: 2
        x: root.implicitWidth - 200
        width: 200; height: root.cards
        radius: 48
        Cover {
            id: cover
            anchors { top: parent.top; topMargin: 20; horizontalCenter: parent.horizontalCenter }
            size: 144
        }
        Column {
            anchors { top: cover.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
            width: 168
            spacing: 4
            component Line: Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
            Line { text: Media.player ? (Media.player.trackTitle || "Untitled") : "No media"; color: Theme.accent; bold: true; font { pixelSize: Theme.px(15) } }
            Line { visible: text !== ""; text: Media.player?.trackAlbum ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
            Line { visible: text !== ""; text: Media.player?.trackArtist ?? ""; color: Theme.variant }
        }
        Controls { anchors { bottom: dancer.top; bottomMargin: 16; horizontalCenter: parent.horizontalCenter } }
        Dancer { id: dancer; anchors { bottom: parent.bottom; bottomMargin: 24; horizontalCenter: parent.horizontalCenter } }
    }
}
