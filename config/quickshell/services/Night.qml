pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Night light through hyprsunset. Follows the hours in Settings; the switch overrules them until the next change.
Singleton {
    id: root
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property real hour: clock.hours + clock.minutes / 60
    readonly property bool planned: Config.s.nightAuto && (Config.s.nightFrom <= Config.s.nightTo
        ? hour >= Config.s.nightFrom && hour < Config.s.nightTo : hour >= Config.s.nightFrom || hour < Config.s.nightTo)
    property var forced: null
    readonly property bool on: forced ?? planned
    property bool missing: false
    onPlannedChanged: forced = null
    function toggle() { forced = !on; }
    function again() { if (sun.running) pace.restart(); }       // the screen forgets it while sleeping
    function time(h) { const m = Math.round(h * 60) % 1440; return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`; }

    // glides between daylight and the chosen warmth
    property real shown: on ? Config.s.nightTemp : 6500
    Behavior on shown { NumberAnimation { duration: 1800 * Config.speed; easing.type: Easing.InOutSine } }
    readonly property bool needed: on || shown < 6450
    readonly property int step: Math.round(shown / 50) * 50
    onStepChanged: if (sun.running && !pace.running) pace.start()
    Timer { id: pace; interval: 90; onTriggered: Quickshell.execDetached(["hyprctl", "-q", "hyprsunset", "temperature", String(root.step)]) }
    Process {
        id: sun
        running: root.needed && !root.missing
        command: ["setpriv", "--pdeathsig", "TERM", "hyprsunset", "--temperature", "6500"]
        onStarted: settle.restart()
        onExited: code => { if (code === 127) root.missing = true; else if (root.needed) retry.start(); }
    }
    Timer { id: retry; interval: 5000; onTriggered: if (root.needed && !root.missing) sun.running = true }
    Timer { id: settle; interval: 350; onTriggered: pace.restart() }
}
