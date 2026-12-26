pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Apps that start when you log in (scripts/startup.py)
Singleton {
    id: root
    property var list: []
    property bool managed: false
    property string error: ""
    readonly property string script: Quickshell.shellPath("scripts/startup.py")
    function run(...a) { error = ""; work.command = ["python3", "-I", script, ...a]; work.running = true; }
    function refresh() { run("list"); }
    Process {
        id: work
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); root.error = d.error ?? ""; if (d.list) { root.list = d.list; root.managed = d.managed; } } catch (e) { root.error = "That did not work"; } } }
    }
    // a moment after the shell, so their icons find the tray. The script does it once for each login
    Timer { running: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== null; interval: 2500; onTriggered: Quickshell.execDetached(["python3", "-I", root.script, "run"]) }
}
