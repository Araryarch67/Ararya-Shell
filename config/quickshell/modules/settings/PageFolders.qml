import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.dialogs

// Folders of other computers, and yours for them (scripts/folders.py)
Column {
    id: root
    spacing: 18
    property var d: ({ missing: [], on: false, seen: false, folders: [], others: [], places: [], host: "", ip: "", only: "", user: "", password: false })
    property bool known: false
    property var found: null
    property var plan: null                  // the shares as they will be, while something is being changed
    property string error: ""
    property string sure: ""
    property bool word: false                // the password is being changed
    readonly property var folders: plan ?? d.folders
    readonly property bool lacks: known && d.missing.includes("samba")
    readonly property string script: Quickshell.shellPath("scripts/folders.py")
    Component.onCompleted: { ask.running = true; look.running = true; }
    function act(...a) { error = ""; quick.command = ["python3", "-I", script, ...a]; quick.running = true; }
    function change(list) { plan = list; error = ""; }
    function save() {
        if (work.running) return;
        const pass = secret.visible ? secret.text : "";
        if (secret.visible && !pass && !d.password && plan?.length && !d.others.length) { error = "Choose a password first. Without one, nobody can open them"; secret.take(); return; }
        error = ""; work.pass = pass; work.command = ["python3", "-I", script, "share", JSON.stringify({ folders: folders.map(f => ({ name: f.name, path: f.path, write: f.write })), password: pass !== "" })]; work.running = true;
    }
    Process { id: ask; command: ["python3", "-I", root.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { root.d = JSON.parse(text); root.known = true; } catch (e) {} } } }
    Process { id: look; command: ["python3", "-I", root.script, "find"]; stdout: StdioCollector { onStreamFinished: { try { root.found = JSON.parse(text); } catch (e) { root.found = []; } } } }
    Process { id: quick; stdout: StdioCollector { onStreamFinished: { try { root.error = JSON.parse(text).error ?? ""; } catch (e) {} ask.running = true; } } }
    Process {
        id: work
        property string pass
        stdinEnabled: true
        onStarted: { if (pass) write(pass + "\n"); pass = ""; stdinEnabled = false; }
        stdout: StdioCollector { onStreamFinished: { let r = {}; try { r = JSON.parse(text); } catch (e) { r = { error: "That did not work" }; } root.error = r.error ?? ""; if (r.done) { root.plan = null; root.word = false; secret.text = ""; } ask.running = true; } }
        onExited: stdinEnabled = true
    }
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "folders") ask.running = true; } }
    FolderDialog {
        id: pick
        title: "The folder to share"
        onAccepted: {
            const p = decodeURIComponent(String(selectedFolder)).replace("file://", ""), l = root.folders;
            if (l.some(f => f.path === p)) return;
            let n = p.split("/").pop().replace(/[^\w .-]/g, "").trim() || "Folder"; const base = n; for (let i = 2; l.concat(root.d.others).some(f => f.name.toLowerCase() === n.toLowerCase()); i++) n = base + " " + i;
            root.change([...l, { name: n, path: p, write: false, gone: false }]);
        }
    }

    Group {
        title: "Open a folder of another computer"
        SetRow {
            title: "Address"; note: "Like \\\\COMPUTER\\folder or sftp://server"
            Field { id: where; width: 280; hint: "\\\\192.168.1.10\\folder"; onSent: if (text.trim()) root.act("open", text.trim()) }
            Btn { main: where.text.trim() !== ""; icon: "folder_open"; word: "Open"; onClicked: if (where.text.trim()) root.act("open", where.text.trim()) }
            Btn { visible: where.text.trim() !== ""; icon: "push_pin"; word: "Keep"; onClicked: { root.act("open", where.text.trim(), ""); where.text = ""; } }
        }
        SetRow { title: "Computers around you"; note: "Windows, NAS and Macs show up in the file manager"; Btn { icon: "lan"; word: "Look around"; onClicked: Quickshell.execDetached(["dolphin", "--new-window", "smb:/"]) } }
        Repeater { model: root.found ?? []; SetRow { required property var modelData; title: modelData.name; note: modelData.address; Btn { icon: "folder_open"; word: "Open"; onClicked: root.act("open", modelData.address) } } }
    }
    Group {
        visible: root.d.places.length > 0
        title: "In the sidebar of your files"
        Repeater { model: root.d.places; SetRow { required property var modelData; title: modelData.name; note: modelData.address; IconButton { icon: "close"; size: 18; tone: Theme.dim; onClicked: root.act("forget", modelData.address) } Btn { icon: "folder_open"; word: "Open"; onClicked: root.act("open", modelData.address) } } }
    }
    Group {
        visible: root.lacks
        title: "Share yours"
        SetRow { title: Jobs.has("folders") ? "Setting up..." : "Sharing needs Samba"; note: "Installs " + root.d.missing.join(", ") + ". Nothing is shared until you choose a folder."; Btn { visible: !Jobs.has("folders"); main: true; icon: "download"; word: "Set up"; onClicked: Jobs.run("Set up shared folders", ["python3", "-I", root.script, "setup"], { only: ["pacman", "systemctl"], tag: "folders" }) } }
    }
    JobStrip { width: root.width; visible: Jobs.now?.tag === "folders" && there }
    Group {
        visible: root.known && !root.lacks
        title: "Share yours"
        Repeater {
            model: root.folders
            SetRow {
                id: mine
                required property var modelData
                required property int index
                title: modelData.name; note: modelData.gone ? "The folder is gone: " + modelData.path : modelData.path + (modelData.write ? ", others can change it" : ", others can only look")
                Btn { icon: mine.modelData.write ? "edit" : "visibility"; word: mine.modelData.write ? "Can change" : "Can look"; onClicked: root.change(root.folders.map((f, i) => i === mine.index ? Object.assign({}, f, { write: !f.write }) : f)) }
                IconButton { icon: "close"; size: 18; tone: Theme.dim; onClicked: root.change(root.folders.filter((f, i) => i !== mine.index)) }
            }
        }
        SetRow { title: root.folders.length ? "Another folder" : "Nothing is shared"; note: "Only people with your password can open it, and only on your own network"; Btn { main: root.folders.length === 0; icon: "create_new_folder"; word: "Choose a folder"; onClicked: pick.open() } }
        SetRow {
            visible: root.folders.length > 0 && (!root.d.password || root.word)
            title: "Password for sharing"; note: `The others type the name “${root.d.user}” and this password. Do not use the one you log in with.`
            Field { id: secret; width: 220; echoMode: TextInput.Password; hint: "New password"; onSent: root.save() }
        }
        SetRow { visible: root.d.folders.length > 0 && root.d.password && !root.word; title: "Password for sharing"; note: `The others type the name “${root.d.user}”`; Btn { icon: "key"; word: "Change"; onClicked: { root.word = true; root.change(root.folders); secret.take(); } } }
        SetRow {
            visible: root.plan !== null
            title: "Not saved yet"; note: "Your password is asked, because this changes the system"
            Btn { icon: "undo"; word: "Undo"; onClicked: { root.plan = null; root.word = false; root.error = ""; } }
            Btn { main: true; icon: work.running ? "hourglass_top" : "check"; word: work.running ? "Saving..." : "Save"; onClicked: root.save() }
        }
    }
    Label { visible: root.error !== ""; leftPadding: 18; width: root.width - 18; wrapMode: Text.Wrap; textFormat: Text.PlainText; color: Theme.critical; text: root.error }
    Group {
        visible: root.d.folders.length > 0 && root.d.on
        title: "How others get there"
        SetRow { title: "Windows"; note: `In the address bar of Explorer: \\\\${root.d.ip || root.d.host}`; Btn { icon: "content_copy"; word: "Copy"; onClicked: Quickshell.clipboardText = "\\\\" + (root.d.ip || root.d.host) } }
        SetRow { title: "macOS, Linux and phones"; note: `smb://${root.d.ip || root.d.host}`; Btn { icon: "content_copy"; word: "Copy"; onClicked: Quickshell.clipboardText = "smb://" + (root.d.ip || root.d.host) } }
    }
    Group {
        visible: root.d.others.length > 0
        title: "From your own smb.conf"
        Repeater { model: root.d.others; SetRow { required property var modelData; title: modelData.name; note: modelData.path } }
    }
    Label { visible: root.d.only !== ""; leftPadding: 18; width: root.width - 18; wrapMode: Text.WordWrap; color: Theme.critical; font.pixelSize: Theme.px(12); text: `Your smb.conf only answers ${root.d.only}, and this computer is ${root.d.ip} now. Others on this network can not open your folders until you change “hosts allow” there.` }
}
