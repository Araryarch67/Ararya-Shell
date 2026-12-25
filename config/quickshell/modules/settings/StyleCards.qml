import QtQuick
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// What the colors of the wallpaper can become. Every card shows its own colors, from the wallpaper you have now
Grid {
    id: root
    property var looks: ({})
    readonly property var styles: [{ v: "tonal-spot", n: "Tonal spot", t: "Calm, close to the wallpaper" }, { v: "vibrant", n: "Vibrant", t: "As colorful as it gets" }, { v: "expressive", n: "Expressive", t: "Playful, another color leads" }, { v: "fidelity", n: "Fidelity", t: "The very color of the wallpaper" },
        { v: "content", n: "Content", t: "Faithful, with a related second" }, { v: "fruit-salad", n: "Fruit salad", t: "Two colors far apart" }, { v: "rainbow", n: "Rainbow", t: "Many colors on plain gray" }, { v: "neutral", n: "Neutral", t: "Almost gray" }, { v: "monochrome", n: "Monochrome", t: "Black, white and gray" }, { v: "smart", n: "Smart", t: "Picks one that suits the picture" }]
        .filter(s => !Object.keys(looks).length || looks["scheme-" + s.v])
    columns: width > 620 ? 5 : 3; spacing: 10
    leftPadding: 14; rightPadding: 14; topPadding: 8; bottomPadding: 8
    readonly property real cell: (width - 28 - (columns - 1) * spacing) / columns
    readonly property string picture: Wallpapers.small(Wallpapers.current)
    onPictureChanged: look()
    Component.onCompleted: look()
    function look() { if (picture && !eye.running) eye.running = true; }
    Process {
        id: eye
        property string at
        command: ["python3", "-I", Wallpapers.themes, "styles", root.picture]
        onStarted: at = root.picture
        stdout: StdioCollector { onStreamFinished: { try { root.looks = JSON.parse(text); } catch (e) {} } }
        onExited: if (at !== root.picture) Qt.callLater(root.look)
    }
    Repeater {
        model: root.styles.length
        Rectangle {
            id: card
            required property int index
            readonly property var s: root.styles[index] ?? ({ v: "", n: "", t: "" })
            readonly property var c: root.looks["scheme-" + s.v] ?? [Theme.base, Theme.surface, Theme.surface, Theme.surface, Theme.surface, Theme.surface]
            readonly property bool on: !Wallpapers.fixed && Config.s.scheme === "scheme-" + s.v
            width: root.cell; height: 142; radius: 22; color: on ? Theme.selected : Theme.surface
            Behavior on color { CAnim {} }
            // a small desktop in these colors
            Rectangle {
                x: 8; y: 8; width: parent.width - 16; height: 66; radius: 15; color: card.c[0]
                Behavior on color { CAnim {} }
                Rectangle { x: 7; y: 7; width: 9; height: parent.height - 14; radius: 4.5; color: card.c[1]
                    Rectangle { x: 2; y: 4; width: 5; height: 14; radius: 2.5; color: card.c[2] } }
                Rectangle { x: 23; y: 7; width: parent.width - 30; height: 22; radius: 8; color: card.c[5]
                    Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.45; height: 6; radius: 3; color: card.c[2] } }
                Row { x: 23; y: 36; spacing: 5
                    Repeater { model: 3; Rectangle { required property int index; width: 22; height: 22; radius: 11; color: card.c[2 + index]; Behavior on color { CAnim {} } } } }
            }
            Label { x: 13; y: 82; width: parent.width - 26; elide: Text.ElideRight; text: card.s.n; bold: true; color: card.on ? Theme.selectedText : Theme.text }
            Label { x: 13; y: 101; width: parent.width - 22; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: card.s.t; color: card.on ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(11) }
            StateLayer { navFirst: card.on; onClicked: { Config.s.scheme = "scheme-" + card.s.v; Wallpapers.theme("wallpaper"); } }
        }
    }
}
