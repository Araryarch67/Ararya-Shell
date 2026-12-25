import QtQuick
import qs.config

Column {
    spacing: 18
    Group {
        title: "Shell font"
        FontPicker { key: "font" }
        SetSlider { title: "Text size"; key: "fontScale"; from: 0.8; to: 1.2; step: 0.05; show: v => Math.round(v * 100) + "%" }
    }
    CursorPicker {}
    Group {
        title: "Shape"
        SetSlider { title: "Corner radius"; note: "Screen frame and panel corners"; key: "radius"; from: 0; to: 40; step: 1; show: v => v + " px" }
        SetSlider { title: "Frame thickness"; note: "Border around the screen"; key: "frame"; from: 2; to: 16; step: 1; show: v => v + " px" }
    }
    Group {
        title: "Animation"
        SetToggle { title: "Reduce motion"; note: "Things fade instead of moving, also windows and workspaces. Websites and GTK apps are asked to do the same"; key: "calm" }
        SetChoice {
            title: "Speed"; key: "speed"
            options: [{ name: "Off", value: 0 }, { name: "Fast", value: 0.6 }, { name: "Normal", value: 1 }, { name: "Relaxed", value: 1.5 }]
        }
    }
}
