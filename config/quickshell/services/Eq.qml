pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Equalizer sepuluh pita; penyaringnya di scripts/eq.sh
Singleton {
    id: root
    readonly property var bands: ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property real most: 12
    readonly property bool on: Config.s.eqOn
    readonly property var gains: bands.map((_, i) => Config.s.eq[i] ?? 0)
    readonly property var presets: [
        { name: "Flat", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { name: "Bass", gains: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
        { name: "Vocal", gains: [-3, -2, -1, 1, 3, 4, 3, 2, 0, -1] },
        { name: "Treble", gains: [0, 0, 0, 0, 0, 0, 2, 4, 5, 6] },
        { name: "Rock", gains: [4, 3, 2, 0, -1, -1, 0, 2, 3, 4] }
    ]
    readonly property string preset: presets.find(p => p.gains.every((g, i) => g === gains[i]))?.name ?? ""

    function put(i, v) {
        const g = gains.slice();
        g[i] = Math.max(-most, Math.min(most, Math.round(v)));
        if (g[i] !== gains[i]) Config.s.eq = g;
    }
    function use(p) { Config.s.eq = p.gains.slice(); }
    function run(cmd) { Quickshell.execDetached([Quickshell.shellPath("scripts/eq.sh"), cmd, ...gains.map(String)]); }

    property bool ready: false
    Timer { running: true; interval: 400; onTriggered: { root.ready = true; if (root.on) root.run("start"); } }
    onOnChanged: if (ready) run(on ? "start" : "stop")
    onGainsChanged: if (ready && on && !live.running) live.start()
    Timer { id: live; interval: 60; onTriggered: root.run("set") }
}
