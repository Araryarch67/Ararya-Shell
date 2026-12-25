import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    spacing: 18
    Group {
        title: "Panels"
        SetToggle { title: "Peek dashboard"; note: "Opens when you hover the top edge of the screen"; key: "peek" }
        SetToggle { title: "Peek quick settings"; note: "Opens when you hover the bottom right corner"; key: "peekQuick" }
        SetToggle { title: "Lyrics"; note: "Sends title and artist to LRCLIB and Better Lyrics while the Media tab is open"; key: "lyrics" }
        SetToggle { title: "Volume and brightness sliders"; note: "Appear on the right when the value changes"; key: "osd" }
        SetToggle { title: "Pop up notifications"; note: "When off, they go straight to the notification center. Critical ones still pop up"; key: "toasts" }
    }
    Group {
        title: "Clipboard"
        SetToggle { title: "Remember what you copy"; note: "The last 200 things, only on this computer. Passwords from a password manager are left out"; key: "clip" }
        SetRow { title: "Pinned things stay"; note: "The rest is forgotten"; Btn { icon: "delete_sweep"; word: "Clear"; onClicked: Clips.clear() } }
    }
    Group {
        title: "Screen recorder"
        SetChoice { title: "Sound"; key: "recSound"; options: [{ name: "Computer", value: "system" }, { name: "Microphone", value: "mic" }, { name: "None", value: "none" }] }
    }
    Group {
        title: "Battery"
        SetChoice { title: "Save power"; note: "No visualizer, blur or shadows, and shorter animations"; key: "saver"; options: [{ name: "On battery", value: "battery" }, { name: "Below 30%", value: "low" }, { name: "Always", value: "always" }, { name: "Never", value: "never" }] }
    }
    Group {
        title: "Updates"
        SetToggle { title: "Look for updates"; note: "Every three hours. The number shows up in the bar"; key: "updCheck" }
        SetRow { title: "Snapshots"; note: Restore.data.on ? "One is taken before every update" : Restore.data.why || "Off"; Btn { icon: "history"; word: "Open"; onClicked: { Shell.updatesPage = 1; Shell.updates = true; } } }
    }
    Group {
        title: "Welcome"
        SetRow { title: "The tour with Rara"; note: "Theme, wallpaper, fonts and the main shortcuts"; Btn { icon: "waving_hand"; word: "Show again"; onClicked: Shell.welcome = true } }
    }
}
