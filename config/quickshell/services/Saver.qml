pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Uses less power on battery: no visualizer, blur or shadows, and shorter animations
Singleton {
    id: root
    readonly property bool on: Config.s.saver === "always" || Sys.hasBattery && !Sys.plugged && (Config.s.saver === "battery" || Config.s.saver === "low" && Sys.battery <= 30)
    Binding { target: Config; property: "saving"; value: root.on }
    function run(what) { work.command = [Quickshell.shellPath("scripts/effects.sh"), what]; work.running = true; }
    property string next: ""
    function ask(what) { if (work.running) next = what; else run(what); }
    onOnChanged: ask(on ? "off" : "on")
    Component.onCompleted: ask(on ? "off" : "on")
    Process { id: work; onExited: Qt.callLater(() => { const n = root.next; root.next = ""; if (n) root.run(n); }) }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded" && root.on) root.ask("again"); }
    }
}
