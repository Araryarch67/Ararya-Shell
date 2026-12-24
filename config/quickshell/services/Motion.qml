pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Reduce motion, outside the shell: Hyprland and the apps. The shell itself looks at Config.calm.
Singleton {
    id: root
    property string next: ""
    function run(what) { if (work.running) { next = what; return; } work.command = [Quickshell.shellPath("scripts/motion.sh"), what]; work.running = true; }
    Process { id: work; onExited: Qt.callLater(() => { const n = root.next; root.next = ""; if (n) root.run(n); }) }
    Component.onCompleted: if (Config.calm) run("calm")
    Connections { target: Config; function onCalmChanged() { root.run(Config.calm ? "calm" : "lively"); } }
    Connections { target: Hyprland; function onRawEvent(event) { if (event.name === "configreloaded" && Config.calm) root.run("calm"); } }
}
