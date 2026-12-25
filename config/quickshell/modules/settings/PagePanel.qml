import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    spacing: 18
    Group {
        title: "Screen edges"
        SetToggle { title: "Dashboard"; note: "Hover the middle of the top edge, or drag it down"; key: "peek" }
        SetToggle { title: "Sound and light"; note: "Hover the middle of the right edge. Pull it for the power buttons, and pull again for the notifications. One long pull, or holding it there, brings everything."; key: "peekSide" }
        SetToggle { title: "Power and sound beside notifications"; note: "They stay to the left of the sidebar. Drag them to the right to hide them, and pull the sidebar to bring them back"; key: "sideKeys" }
        SetToggle { title: "Quick settings"; note: "Hover the lower right, along the bottom or the side"; key: "peekQuick" }
        SetToggle { title: "Sound, network, Bluetooth and battery"; note: "Point at their icons in the bar. A click keeps the panel open"; key: "peekBar" }
        SetRow { title: "Always there"; note: "Drag or scroll up at the bottom: launcher. Drag the top right corner: notifications. Scroll at the top left: workspaces. Scroll on the right: volume, and higher up brightness. Drag a panel back to its edge to close it" }
        SetRow { title: "Touchpad"; note: "3 fingers up: all workspaces, down: dashboard. 4 fingers up: launcher, down: quick settings, left and right: volume"; Btn { icon: "swipe"; word: "Change"; onClicked: Shell.setUp("gestures") } }
    }
    Group {
        title: "Panels"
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
