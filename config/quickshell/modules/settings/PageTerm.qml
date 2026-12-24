import QtQuick
import qs.config

Column {
    spacing: 18
    Group {
        title: "Kitty font"
        FontPicker { key: "termFont"; mono: true }
        SetSlider { title: "Size"; key: "termSize"; from: 8; to: 20; step: 0.5; show: v => v + " pt" }
    }
    Group {
        title: "Window"
        SetSlider { title: "Background opacity"; note: "Applies to newly opened kitty windows"; key: "termOpacity"; from: 0.5; to: 1; step: 0.02; show: v => Math.round(v * 100) + "%" }
    }
}
