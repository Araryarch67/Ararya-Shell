pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Which app opens what. The work is done by scripts/default-apps.py.
Singleton {
    id: root
    property var roles: []
    property string error: ""
    readonly property string script: Quickshell.shellPath("scripts/default-apps.py")
    readonly property string shell: roles.find(r => r.role === "terminal")?.exec || "kitty"

    // the app of a window. Asked again once the list of apps is read, right after the start it is still empty
    readonly property int known: DesktopEntries.applications.values.length
    function entry(id) { return known >= 0 && id ? DesktopEntries.heuristicLookup(id) : null; }
    // opens an app by its name in the menu; false when it is not there
    function start(id) {
        const e = DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id);
        if (!e) return false;
        Quickshell.execDetached({ command: e.runInTerminal ? terminal(e.command) : Sys.onCard([...e.command]), workingDirectory: e.workingDirectory, environment: { MALLOC_CONF: null, J2D_UISCALE: String(Math.max(1, Math.round(Hyprland.focusedMonitor?.scale ?? 1))) } });
        return true;
    }
    // a command to run inside the default terminal
    function terminal(command) {
        const t = shell.split(" ");
        return [...t, ...(/(^|\/)(kitty|foot|footclient)$/.test(t[0]) ? [] : /gnome-terminal|kgx|ptyxis/.test(t[0]) ? ["--"] : /wezterm/.test(t[0]) ? ["start", "--"] : ["-e"]), ...command];
    }
    function refresh() { if (ask.running) again = true; else ask.running = true; }
    property bool again: false
    function set(role, id) {
        roles = roles.map(r => r.role === role ? Object.assign({}, r, { now: id }) : r);   // at once; read back after
        put.exec(["python3", script, "set", role, id]);
    }
    Process {
        id: ask
        running: true
        command: ["python3", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.roles = JSON.parse(text); } catch (e) { console.warn("default apps:", e); } } }
        onExited: if (root.again) { root.again = false; Qt.callLater(root.refresh); }
    }
    Process {
        id: put
        stderr: StdioCollector { id: said }
        onExited: code => { root.error = code === 0 ? "" : said.text.trim(); root.refresh(); }
    }
}
