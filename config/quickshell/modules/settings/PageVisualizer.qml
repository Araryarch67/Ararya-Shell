import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.visualizer

Column {
    spacing: 18
    readonly property var percent: v => Math.round(v * 100) + "%"
    // how it looks, also without music
    Rectangle {
        width: parent.width; height: 210; radius: 28; color: Theme.card; clip: true
        VizView { anchors { fill: parent; margins: 14 } }
        Component.onCompleted: { Spectrum.viewers++; Spectrum.previews++; }
        Component.onDestruction: { Spectrum.viewers--; Spectrum.previews--; }
    }
    Group {
        title: "Desktop visualizer"
        SetToggle { title: "Show on the desktop"; note: "Moves with whatever is playing, and fades out when it is quiet"; key: "viz" }
        PickRow {
            title: "Style"
            options: [{ name: "Bars", value: "bars" }, { name: "Split", value: "split" }, { name: "Dots", value: "dots" }, { name: "Blocks", value: "blocks" }, { name: "Wave", value: "wave" }, { name: "Ribbon", value: "ribbon" }, { name: "Radial", value: "radial" }, { name: "Orb", value: "orb" }]
            value: Config.s.vizStyle
            onPicked: v => Config.s.vizStyle = v
        }
        SetSlider { title: "Bands"; key: "vizBars"; from: 16; to: 96; step: 8 }
        SetToggle { title: "Mirror"; note: "Bass in the middle, treble on both ends"; key: "vizMirror" }
        SetSlider { title: "Glow"; key: "vizGlow"; from: 0; to: 1; step: 0.05; show: percent }
        SetToggle { title: "Peaks"; note: "The highest point hangs a moment, then falls"; key: "vizPeaks" }
        SetToggle { visible: ["bars", "dots", "blocks"].includes(Config.s.vizStyle); title: "Reflection"; note: "As if it stood on glass"; key: "vizReflect" }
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
