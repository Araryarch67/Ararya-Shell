import QtQuick
import QtQuick.Dialogs
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.disks
import qs.modules.settings

// Arch, the AUR, Flatpak and firmware, and the programs you build from Git yourself
Flickable {
    id: root
    readonly property var d: Updates.data
    property string open: ""
    function many(id) { const n = d.updates.filter(u => u.from === id).length; return n === 0 ? "Up to date" : n === 1 ? "One update" : n + " updates"; }
    clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
    FolderDialog { id: folder; title: "The folder of a program from Git"; onAccepted: Updates.source(["add", decodeURIComponent(String(selectedFolder)).replace("file://", "")]) }
    Connections { target: Updates; function onAddedChanged() { if (Updates.added) root.open = Updates.added; } }
    Column {
        id: col
        width: root.width; spacing: 14
        Group {
            SetRow { title: "Arch"; note: Updates.data.error || root.many("arch") }
            SetRow { title: "AUR"; note: root.d.helper ? `${root.many("aur")}. Built with ${root.d.helper}, which shows you what it is about to run` : "Needs yay or paru to build packages" }
            SetRow { title: "Flatpak"; note: root.d.flatpak ? root.many("flatpak") : "Apps from Flathub, apart from the system"
                Btn { visible: Updates.data.checked > 0 && !root.d.flatpak; icon: "download"; word: "Install Flatpak"; onClicked: Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", "sudo pacman -S --needed flatpak; qs ipc call updates again; echo; read -p 'Press Enter to close.' x"])) } }
            SetRow { visible: root.d.firmware; title: "Firmware"; note: root.many("firmware") + ". Never part of Update all, because it restarts the computer" }
        }
        Group {
            title: "Programs you build from Git"
            SetRow { visible: root.d.sources.length === 0; title: "None yet"; note: "Add a program you built yourself. You hear about new commits, and one button gets and builds them" }
            Repeater {
                model: ScriptModel { values: root.d.sources; objectProp: "name" }
                Column {
                    id: one
                    required property var modelData
                    readonly property var s: modelData
                    readonly property bool more: root.open === s.name || s.build === ""
                    width: col.width
                    SetRow { title: one.s.name; note: one.s.error || [one.s.build === "" ? "Say how it is built, then it can be updated" : one.s.behind ? `${one.s.behind} new ${one.s.behind === 1 ? "commit" : "commits"}: ${one.s.log[0]}` : one.s.waits ? "Not built yet" : "Up to date", one.s.now, one.s.short].filter(x => x).join("  \u00b7  ")
                        Btn { visible: one.s.web !== ""; icon: "open_in_new"; word: "Page"; onClicked: Qt.openUrlExternally(one.s.web) }
                        Btn { visible: one.s.build !== ""; icon: one.more ? "expand_less" : "tune"; word: one.more ? "Close" : "Manage"; onClicked: root.open = one.more ? "" : one.s.name }
                        Btn { visible: !!one.s.waits && one.s.build !== ""; main: true; icon: "download"; word: one.s.behind ? "Update" : "Build"; onClicked: Updates.install(["git:" + one.s.name]) } }
                    SetRow { visible: one.more; title: "How it is built"; note: one.s.build === "" && one.s.guess ? "This is a guess from its files. Read it, then press Use it" : "Runs in its folder, only when you update it"
                        Field { id: how; width: 330; value: one.s.build || one.s.guess; hint: "make && make install"; onSent: use.clicked() }
                        Btn { id: use; main: one.s.build === ""; icon: "check"; word: one.s.build === "" ? "Use it" : "Save"; onClicked: if (how.text.trim()) Updates.source(["build", one.s.name, how.text.trim()]) } }
                    SetRow { visible: one.more; title: "Take it off the list"; note: "Its folder and the program stay"; HoldButton { implicitHeight: 36; icon: "link_off"; word: "Hold to take off"; onHeld: { fill = 0; root.open = ""; Updates.source(["forget", one.s.name]); } } }
                }
            }
            SetRow { title: "Add one"; note: Updates.wrong || (Updates.working ? "One moment" : "A Git address goes to ~/.local/src. Only add what you trust: building runs its code")
                Field { id: at; width: 250; hint: "https://github.com/..."; wrong: Updates.wrong !== ""; onSent: go.clicked() }
                Btn { id: go; icon: Updates.working ? "hourglass_top" : "add"; word: "Add"; onClicked: if (at.text.trim() && !Updates.working) { Updates.source(["add", at.text.trim()]); at.text = ""; } }
                Btn { icon: "folder_open"; word: "A folder"; onClicked: folder.open() } }
        }
    }
}
