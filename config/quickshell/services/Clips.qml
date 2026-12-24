pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Clipboard history. scripts/clip.py keeps it on disk, wl-paste tells about new things.
Singleton {
    id: root
    readonly property string script: Quickshell.shellPath("scripts/clip.py")
    readonly property string folder: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/ararya/clipboard"
    property var items: []
    function run(...a) { Quickshell.execDetached(["python3", "-I", script, ...a]); }
    function copy(id) { run("copy", id); }
    function pin(id) { items = items.map(i => i.id === id ? Object.assign({}, i, { pin: !i.pin }) : i); run("pin", id); }
    function forget(id) { items = items.filter(i => i.id !== id); run("delete", id); }
    function clear() { items = items.filter(i => i.pin); run("clear"); }

    FileView {
        id: index
        path: root.folder + "/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.items = JSON.parse(text()); } catch (e) {} }
        onLoadFailed: again.start()        // not there before the first copy
    }
    Timer { id: again; interval: 3000; onTriggered: index.reload() }
    component Watch: Process {
        property string kind
        running: Config.s.clip
        command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--type", kind, "--watch", "python3", "-I", root.script, "store"]
    }
    Watch { kind: "text" }
    Watch { kind: "image/png" }
}
