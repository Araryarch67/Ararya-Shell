pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Sound levels for the desktop visualizer, 0 to 1 per band. Runs only while something shows them.
Singleton {
    id: root
    property int viewers: 0             // visualizers that can be seen right now
    readonly property int bands: Config.s.vizBars
    property int previews: 0            // small ones in Settings, which play something of their own when it is quiet
    property var levels: []
    property var peaks: []              // they hang a moment, then fall
    property real bass: 0
    property real time: 0               // moves only with sound
    property bool silent: true
    readonly property bool demo: (Shell.placing || previews > 0) && silent    // something to look at while placing

    Process {
        id: feed
        running: Config.s.viz && root.viewers > 0 && !retry.running
        command: [Quickshell.shellPath("scripts/spectrum.sh"), String(root.bands), "60"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(" ");
                let up = false;
                for (let i = 0; i < v.length; i++) { v[i] = v[i] / 1000; if (v[i] > 0) up = true; }
                if (up || !root.demo) root.put(v.slice(0, v.length / 2), v.slice(v.length / 2), 1 / 60);
                root.silent = !up;
            }
        }
        onRunningChanged: if (!running) root.silent = true
        onExited: code => { if (code !== 0 && Config.s.viz && root.viewers > 0) retry.start(); }
    }
    function put(now, tops, dt) {
        const n = Math.max(1, Math.round(now.length / 8)); let sum = 0;
        for (let i = 0; i < n; i++) sum += now[i];
        bass = sum / n; time += dt * (0.6 + bass); levels = now; peaks = tops;
    }
    onBandsChanged: if (feed.running) feed.signal(15)
    Timer { id: retry; interval: 1500 }

    Timer {
        property real t: 0
        interval: 33; repeat: true; running: root.demo
        onTriggered: {
            t += 0.09;
            const now = Array.from({ length: root.bands }, (_, i) => {
                const x = i / root.bands;
                return Math.max(0.05, (0.45 + 0.3 * Math.sin(x * 9 + t) + 0.2 * Math.sin(x * 23 - t * 1.7)) * (1 - x * 0.45));
            });
            root.put(now, now.map((v, i) => Math.max(v, (root.peaks[i] ?? 0) - 0.012)), 0.033);
        }
    }
}
