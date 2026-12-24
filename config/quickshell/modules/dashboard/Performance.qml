import QtQuick
import qs.config
import qs.components
import qs.services

// Kartu besar CPU dan RAM, penyimpanan, dan tangki baterai
Item {
    id: root
    readonly property bool tank: Sys.hasBattery       // without a battery the other cards take its place
    readonly property int half: tank ? 400 : 481
    implicitWidth: 400 * 2 + 12 * 2 + 150
    implicitHeight: 150 * 2 + 12

    component Hero: Card {
        id: hero
        property string glyph
        property string name
        property string note
        property real value
        property string extra
        property color tone: Theme.accent
        width: root.half; height: 150
        page: 2
        Row {
            x: 20; y: 18; spacing: 10
            Icon { anchors.verticalCenter: parent.verticalCenter; text: hero.glyph; size: 22; color: hero.tone }
            Label { anchors.verticalCenter: parent.verticalCenter; text: hero.name; bold: true; font { pixelSize: Theme.px(16) } }
        }
        Label { x: 20; y: 50; width: 230; elide: Text.ElideRight; text: hero.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
        Label { x: 20; y: 104; visible: hero.extra !== ""; text: hero.extra; color: hero.tone; bold: true; font { pixelSize: Theme.px(20) } }
        Ring {
            anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
            width: 106; height: 106; stroke: 8
            value: hero.value; tone: hero.tone
            Behavior on value { Anim {} }
            Label { anchors.centerIn: parent; text: Math.round(hero.value * 100) + "%"; bold: true; font { pixelSize: Theme.px(20) } }
        }
    }
    Hero { glyph: "memory"; name: "CPU"; note: Sys.cpuName; value: Sys.cpu; extra: Sys.temp > 0 ? Sys.temp + "\u00b0C" : "" }
    Hero { x: root.half + 12; order: 1; glyph: "memory_alt"; name: "Memory"; note: Sys.ramText; value: Sys.ram; tone: Theme.variant }

    Card {
        page: 2; order: 2
        y: 162; width: root.tank ? 812 : root.implicitWidth; height: 150
        Row {
            x: 20; y: 18; spacing: 10
            Icon { anchors.verticalCenter: parent.verticalCenter; text: "hard_drive"; size: 22; color: Theme.accent }
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Storage"; bold: true; font { pixelSize: Theme.px(16) } }
        }
        Label { anchors { right: parent.right; rightMargin: 22 } y: 20; text: Sys.diskText; color: Theme.variant }
        Rectangle {
            x: 20; y: 84; width: parent.width - 40; height: 14; radius: 7; color: Theme.line
            Rectangle {
                width: Math.max(14, parent.width * Sys.disk); height: 14; radius: 7; color: Theme.accent
                Behavior on width { Anim {} }
            }
        }
    }
    Card {
        page: 2; order: 3
        visible: root.tank
        x: 824; width: 150; height: 312
        clip: true
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * Sys.battery / 100
            radius: 28
            color: Sys.low ? Theme.critical : Theme.selected
            Behavior on height { Anim {} }
        }
        Column {
            anchors.centerIn: parent
            spacing: 6
            Battery { anchors.horizontalCenter: parent.horizontalCenter; upright: true; width: 32; height: 54; tone: Theme.selectedText }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Sys.battery + "%"; color: Theme.selectedText; bold: true; font { pixelSize: Theme.px(26) } }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Sys.plugged ? "Plugged in" : "On battery"; color: Theme.selectedText; font.pixelSize: Theme.px(12) }
        }
    }
}
