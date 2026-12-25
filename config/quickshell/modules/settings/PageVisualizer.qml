import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    spacing: 18
    readonly property var percent: v => Math.round(v * 100) + "%"
    Group {
        title: "Desktop visualizer"
        SetToggle { title: "Show on the desktop"; note: "Moves with whatever is playing, and fades out when it is quiet"; key: "viz" }
        SetToggle { title: "In front of apps too"; note: "Clicks go through it. It hides while something is full screen"; key: "vizOver" }
        SetSlider { visible: Config.s.vizOver; title: "Strength over apps"; key: "vizFade"; from: 0.15; to: 1; step: 0.05; show: percent }
        PickRow {
            title: "Style"
            options: [{ name: "Bars", value: "bars" }, { name: "Split", value: "split" }, { name: "Dots", value: "dots" }, { name: "Wave", value: "wave" }, { name: "Radial", value: "radial" }]
            value: Config.s.vizStyle
            onPicked: v => Config.s.vizStyle = v
        }
        SetSlider { title: "Bands"; key: "vizBars"; from: 16; to: 96; step: 8 }
        SetToggle { title: "Mirror"; note: "Bass in the middle, treble on both ends"; key: "vizMirror" }
    }
    Group {
        title: "Place"
        SetRow {
            title: "Place by hand"; note: "Drag it around on the desktop"
            Rectangle {
                width: word.implicitWidth + 36; height: 36; radius: 18; color: Theme.accent
                Label { id: word; anchors.centerIn: parent; text: "Move"; bold: true; color: Theme.accentText }
                StateLayer { tint: Theme.accentText; onClicked: { Config.s.viz = true; Shell.place(); } }
            }
        }
        SetSlider { title: "Width"; key: "vizW"; from: 0.1; to: 1; step: 0.02; show: percent }
        SetSlider { title: "Height"; key: "vizH"; from: 0.06; to: 1; step: 0.02; show: percent }
        SetSlider { title: "Across"; key: "vizX"; from: 0; to: 1; step: 0.02; show: percent }
        SetSlider { title: "Down"; key: "vizY"; from: 0; to: 1; step: 0.02; show: percent }
    }
}
