import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// Asks for a file in one of our windows, with the same window that apps get. Used like the FileDialog of Qt, which looks like nothing here:
//   FileDialog { id: ask; nameFilters: ["Pictures (*.png *.jpg)", "All files (*)"]; onAccepted: use(selectedFile) }   and   ask.open()
Scope {
    id: root
    enum Mode { OpenFile, OpenFiles, SaveFile }
    property string title: ""
    property int fileMode: FileDialog.OpenFile
    property bool folders: false
    property var nameFilters: []
    property string currentFile: ""       // file:// and what to call it, for saving
    property string currentFolder: ""     // a path to start in, instead of Downloads
    property string defaultSuffix: ""
    property var selectedFiles: []        // as file://
    readonly property string selectedFile: selectedFiles[0] ?? ""
    signal accepted()
    signal rejected()
    readonly property bool save: fileMode === FileDialog.SaveFile

    property var q: null                  // the question while the window is open
    function open() { if (!q && !ask.running) ask.running = true; }
    // "Pictures (*.png *.jpg)" is a name and patterns
    function kind(text) {
        const m = text.match(/^(.*?)\s*\(([^)]*)\)\s*$/);
        return m ? { name: m[1], globs: m[2].split(/\s+/).filter(g => g) } : { name: text, globs: ["*"] };
    }
    function show(where) {
        const at = decodeURIComponent(currentFile).replace("file://", ""), cut = at.lastIndexOf("/");
        q = { kind: "files", app: "Ararya Shell", title, save, folders, many: fileMode === FileDialog.OpenFiles, filters: nameFilters.map(kind), filter: 0, choices: [], suffix: defaultSuffix,
            folder: cut > 0 ? at.slice(0, cut) : currentFolder, name: at.slice(cut + 1), places: where.places ?? [], recent: save || folders ? [] : where.recent ?? [] };
    }
    function done(a) {
        if (!q) return;
        q = null;
        if (!a) { rejected(); return; }
        selectedFiles = a.files.map(p => Files.url(p));
        accepted();
    }
    Process {
        id: ask
        command: ["python3", "-I", Quickshell.shellPath("scripts/files.py"), "places"]
        stdout: StdioCollector { onStreamFinished: { let where = {}; try { where = JSON.parse(text); } catch (e) {} root.show(where); } }
    }
    LazyLoader { active: root.q !== null; FileWindow { q: root.q ?? ({}); onAnswer: a => Qt.callLater(root.done, a) } }
}
