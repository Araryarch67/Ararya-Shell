import QtQuick
import qs.config

Column {
    spacing: 18
    Group {
        title: "Panels"
        SetToggle { title: "Peek dashboard"; note: "Opens when you hover the top edge of the screen"; key: "peek" }
        SetToggle { title: "Volume and brightness sliders"; note: "Appear on the right when the value changes"; key: "osd" }
        SetToggle { title: "Notifications"; note: "When off, only critical ones appear"; key: "toasts" }
    }
}
