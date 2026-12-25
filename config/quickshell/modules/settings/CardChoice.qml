import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// Which graphics card works for which app, and tools for AI (scripts/gpu.py)
Column {
    id: root
    spacing: 18
    width: parent?.width ?? 0
    property var st: null
    property var sizes: ({})
    property var said: ({})               // what a try answered
    property string trying: ""
    property bool adding: false
    readonly property string script: Quickshell.shellPath("scripts/gpu.py")
    readonly property bool two: (st?.cards.length ?? 0) > 1 && st.nvidia
    readonly property string first: ({ intel: "Intel", amd: "AMD", nvidia: "NVIDIA" })[st?.cards[0]?.maker] ?? "Main card"
    Process { id: ask; running: true; command: ["python3", "-I", root.script, "state"]; stdout: StdioCollector { onStreamFinished: { try { const n = JSON.parse(text); if (JSON.stringify(n) !== JSON.stringify(root.st)) root.st = n; } catch (e) {} } } }
    Timer { running: true; interval: 6000; repeat: true; onTriggered: ask.running = true }
    Process { id: set; onExited: ask.running = true }
    function put(...a) { set.command = ["python3", "-I", script, ...a]; set.running = true; }
    Process {
        id: tryIt
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "try", root.trying]
        stdout: StdioCollector { onStreamFinished: { let r = { ok: false, text: "No answer" }; try { r = JSON.parse(text.trim().split("\n").pop()); } catch (e) {} root.said = Object.assign({}, root.said, { [root.trying]: r }); root.trying = ""; } }
    }
    function test(what) { if (trying) return; trying = what; tryIt.running = true; }
    // the sizes, one after another
    readonly property var unknown: st ? Object.keys(st.sets).filter(k => !st.sets[k].have && sizes[k] === undefined) : []
    Process { id: size; running: root.unknown.length > 0; command: ["python3", "-I", root.script, "size", root.unknown[0] ?? "cuda"]; stdout: StdioCollector { onStreamFinished: { try { const r = JSON.parse(text); root.sizes = Object.assign({}, root.sizes, { [r.set]: r.down }); } catch (e) {} } } }
    function human(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB"; }

    Group {
        visible: root.two
        title: "Which card does the work"
        Row {
            x: 14; topPadding: 8; bottomPadding: 4; spacing: 10
            Repeater {
                model: [{ id: "auto", name: "Both", icon: "balance", note: "The best balance" }, { id: "nvidia", name: "NVIDIA", icon: "bolt", note: "Fastest, uses more battery" }, { id: "main", name: root.first + " only", icon: "energy_savings_leaf", note: "Longest battery" }]
                Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool on: root.st?.mode === modelData.id
                    width: (root.width - 48) / 3; height: 104; radius: on ? 30 : 18; color: on ? Theme.accent : Theme.surface
                    Behavior on color { CAnim {} }
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Column {
                        anchors.centerIn: parent; spacing: 4
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; text: card.modelData.icon; size: 26; filled: card.on; color: card.on ? Theme.accentText : Theme.variant }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.modelData.name; bold: true; color: card.on ? Theme.accentText : Theme.text }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.modelData.note; font.pixelSize: Theme.px(11); color: card.on ? Theme.accentText : Theme.dim }
                    }
                    StateLayer { onClicked: root.put("all", card.modelData.id) }
                }
            }
        }
        Label { x: 18; width: root.width - 36; bottomPadding: 10; topPadding: 4; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: root.st?.mode === "auto" ? root.first + " draws the desktop and most apps. Games and the apps below use NVIDIA, which sleeps the rest of the time." : "Counts for apps you open from now on. The ones that are open keep their card." }
        Repeater {
            model: ScriptModel { values: Object.keys(root.st?.apps ?? {}) }
            SetRow {
                id: app
                required property string modelData
                readonly property var entry: DesktopEntries.byId(modelData)
                title: entry?.name ?? modelData
                Chips { width: 236; value: root.st?.apps[app.modelData]; options: [{ name: "NVIDIA", value: "nvidia" }, { name: root.first, value: "main" }, { name: "Same as all", value: "auto" }]; onPicked: v => root.put("app", app.modelData, v) }
            }
        }
        SetRow { title: "One app on another card"; note: "It always opens there, from everywhere"; Btn { icon: root.adding ? "close" : "add"; word: root.adding ? "Close" : "Choose app"; onClicked: root.adding = !root.adding } }
        Column {
            visible: root.adding; x: 18; width: root.width - 36; spacing: 8; bottomPadding: 12
            Field { id: find; width: parent.width; hint: "Search an app"; onVisibleChanged: if (visible) take() }
            ListView {
                width: parent.width; height: 230; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: root.adding ? [...DesktopEntries.applications.values].filter(e => !root.st?.apps[e.id] && e.name.toLowerCase().includes(find.text.trim().toLowerCase())).sort((a, b) => a.name.localeCompare(b.name)) : [] }
                delegate: Item {
                    id: line
                    required property var modelData
                    width: ListView.view?.width ?? 0; height: 46
                    IconImage { x: 8; anchors.verticalCenter: parent.verticalCenter; implicitSize: 28; source: Quickshell.iconPath(line.modelData.icon, "application-x-executable") }
                    Label { x: 48; width: parent.width - 240; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: line.modelData.name }
                    Row { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } spacing: 6; Btn { word: "NVIDIA"; onClicked: { root.put("app", line.modelData.id, "nvidia"); root.adding = false; } } Btn { word: root.first; onClicked: { root.put("app", line.modelData.id, "main"); root.adding = false; } } }
                }
            }
        }
    }
    Group {
        visible: !!root.st && (root.st.nvidia || root.st.npu)
        title: "AI and computing"
        Repeater {
            model: [
                { id: "cuda", name: "CUDA", note: "NVIDIA's toolkit with nvcc and cuDNN, for training and computing", try: "cuda", nv: true },
                { id: "torch", name: "PyTorch with CUDA", note: "The most used library for AI learning, for Python", try: "torch", nv: true },
                { id: "ollama", name: "Ollama", note: "Chat models on your own computer", nv: true },
                { id: "docker", name: "NVIDIA for containers", note: "Docker and Podman may use the card", nv: true, need: "docker" },
                { id: "npu", name: "NPU", note: "The AI part of your Intel processor, with OpenVINO. Saves battery", try: "npu", npu: true },
                { id: "opencl", name: "OpenCL", note: "For Blender, DaVinci Resolve and others" }
            ]
            SetRow {
                id: set_
                required property var modelData
                readonly property var s: root.st?.sets[modelData.id]
                readonly property var r: root.said[modelData.try ?? ""]
                visible: !(modelData.nv && !root.st?.nvidia) && !(modelData.npu && !root.st?.npu) && !(modelData.need && !root.st?.[modelData.need])
                title: modelData.name
                note: root.trying && root.trying === modelData.try ? "Calculating..." : r ? r.text : modelData.note + (s && !s.have && root.sizes[modelData.id] ? `. Downloads ${root.human(root.sizes[modelData.id])}` : "")
                Icon { visible: !!set_.r; anchors.verticalCenter: parent.verticalCenter; size: 20; filled: true; text: set_.r?.ok ? "check_circle" : "error"; color: set_.r?.ok ? Theme.accent : Theme.critical }
                Btn { visible: !!set_.modelData.try && ((set_.s?.have ?? false) || set_.modelData.id === "cuda"); icon: "play_arrow"; word: "Try"; onClicked: root.test(set_.modelData.try) }
                Btn { visible: !!set_.s && !set_.s.have; main: true; icon: "download"; word: "Install"; onClicked: Jobs.run(set_.modelData.name, ["python3", "-I", root.script, "install", set_.modelData.id], { only: ["pacman", "usermod", "systemctl", "nvidia-ctk"] }) }
                Label { visible: set_.s?.have ?? false; anchors.verticalCenter: parent.verticalCenter; text: "Installed"; color: Theme.dim }
            }
        }
    }
}
