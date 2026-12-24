pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Waiting updates and Arch news (scripts/updates.py). Looks every three hours.
Singleton {
    id: root
    property var data: ({ updates: [], news: [], download: 0, restart: false, last: 0, checked: 0, error: "" })
    readonly property int count: data.updates.length
    readonly property bool busy: ask.running
    readonly property var fresh: data.news.filter(n => n.fresh)
    function size(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " KB"; }
    function check() { ask.running = true; }
    // in a terminal of its own, so it goes on whatever happens to the shell
    function install() {
        Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'sudo pacman -Syu; code=$?; echo; if [ $code = 0 ]; then echo "Done. You can close this window."; else echo "It stopped. Read the lines above."; fi; read -r _']));
    }
    Timer { running: Config.s.updCheck; interval: 45000; onTriggered: { root.check(); every.start(); } }
    Timer { id: every; interval: 3 * 3600 * 1000; repeat: true; onTriggered: if (Config.s.updCheck) root.check() }
    FileView { path: "/var/log/pacman.log"; watchChanges: true; preload: false; onFileChanged: if (root.data.checked) after.restart() }
    Timer { id: after; interval: 6000; onTriggered: root.check() }
    Process {
        id: ask
        command: ["python3", "-I", Quickshell.shellPath("scripts/updates.py")]
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (d.error) d.updates = root.data.updates; root.data = d; } catch (e) {} } }
    }
}
