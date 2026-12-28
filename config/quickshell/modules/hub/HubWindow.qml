import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.auth
import qs.modules.settings
import "../../services/pages.js" as Pages

// Ararya Hub: every Ararya app, the quick tools and all settings behind one search
FloatingWindow {
    id: win
    title: "Ararya Hub"
    color: Theme.base
    property size fit: Shell.room(1040, 720)
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit
    onClosed: Shell.hub = false
    readonly property var apps: [
        { id: "settings", name: "Settings", icon: "settings", petals: 8, note: "Wi-Fi, sound, look, everything", state: Config.s.palette === "wallpaper" ? "Colors from the wallpaper" : "", find: "ararya shell preferences", go: () => Shell.settings = true },
        { id: "updates", name: "Updates", icon: "deployed_code_update", petals: 6, note: (Updates.arch ? "Arch, AUR" : Updates.distro) + ", Flatpak, Git, firmware", state: Updates.next ? "Ararya Shell " + Updates.next + " is out" : Updates.count ? Updates.count + (Updates.count === 1 ? " update" : " updates") : "Up to date", hot: Updates.count > 0 || Updates.next !== "", find: "pacman upgrade news", go: () => { Shell.updatesPage = 0; Shell.updates = true; } },
        { id: "store", name: "Store", icon: "storefront", petals: 8, note: "Find, install and remove apps", state: Jobs.has("store") ? "Working on " + (Jobs.open.find(j => j.tag === "store")?.title ?? "") : "", find: "apps software install uninstall remove program flatpak flathub aur pacman shop", go: () => Shell.store = true },
        { id: "monitor", name: "Monitor", icon: "monitoring", petals: 5, note: "What uses the computer right now", state: `Processor ${Math.round(Sys.cpu * 100)}%, memory ${Math.round(Sys.ram * 100)}%`, find: "task manager process cpu ram kill", go: () => Shell.monitoring = true },
        { id: "disks", name: "Disks", icon: "hard_drive", petals: 4, note: "Partitions, formats, health", find: "partition format usb iso mount", go: () => Shell.disks = true },
        { id: "fonts", name: "Fonts", icon: "font_download", petals: 7, note: "See, install and remove fonts", state: Config.s.font, find: "google nerd ttf typeface", go: () => Shell.fonts = true },
        { id: "game", name: "Game", icon: "trophy", petals: 9, note: "Every game in one place", state: "", find: "steam epic gog lutris playstation vulkan proton wine gamemode mangohud fps compatibility ge dw protonup", go: () => Shell.game = true },
        { id: "emulator", name: "Emulator", icon: "developer_board", petals: 6, note: "Windows and Linux in a window", find: "qemu virtual machine gpu passthrough", go: () => Shell.emulator = true },
        { id: "runner", name: "Runner", icon: "play_circle", petals: 7, note: "Opens .exe, .msi, .apk and .dmg", find: "windows wine proton umu android apk exe msi dmg macos darling install setup program compatibility", go: () => Shell.runner = true },
        { id: "assist", name: "Assistant", icon: "auto_awesome", petals: 6, note: "AI finds what is wrong", find: "ai gemini help debug error log fix problem", go: () => Shell.assist = true },
        { id: "dev", name: "Dev", icon: "code_blocks", petals: 8, note: "Web sites, databases, projects", find: "laravel php wordpress mail port node_modules cargo neovim", go: () => Shell.dev = true },
        { id: "backup", name: "Backup", icon: "backup", petals: 5, note: "Your files on another disk", state: Backup.known && Backup.data.set && Backup.data.last ? "Last one " + Qt.formatDateTime(new Date(Backup.data.last * 1000), "d MMM") : "", find: "restic save files", go: () => Shell.backup = true },
        { id: "restore", name: "Restore", icon: "history", petals: 9, note: "The system as it was before", find: "snapshot rollback btrfs snapper", go: () => { Shell.updatesPage = 1; Shell.updates = true; } },
        { id: "phone", name: "Phone", icon: "smartphone", petals: 4, note: "Files, calls and messages", state: Phone.near.length ? Phone.near[0].name + " is here" : "", find: "kde connect android send", go: () => Shell.phone = true },
        { id: "arcade", name: "Arcade", icon: "stadia_controller", petals: 7, note: "Focus, stages and score", state: Score.points ? Score.points + " points" : "", find: "pomodoro timer game rara", go: () => Shell.arcade = true }
    ]
    readonly property var tools: [
        { name: "Wallpaper", icon: "wallpaper", find: "background picture", go: () => Shell.launcher(">wallpaper ") },
        { name: "Wallpaper style", icon: "grid_view", find: "ascii art characters dots pixels bricks dither pacman", go: () => { Shell.wallsPage = 1; Shell.walls = true; } },
        { name: "More wallpapers", icon: "travel_explore", find: "download bank jakoolit", go: () => { Shell.wallsPage = 2; Shell.walls = true; } },
        { name: "Screenshot", icon: "screenshot_region", find: "capture area", go: () => Shell.shot("area") },
        { name: "Record", icon: "videocam", find: "video screen", go: () => Shell.shot("record") },
        { name: "Text from screen", icon: "document_scanner", find: "ocr copy", go: () => Shell.shot("text") },
        { name: "Pick a color", icon: "colorize", find: "hex dropper", go: () => Shell.shot("color") },
        { name: "Clipboard", icon: "content_paste", find: "copy history", go: () => Shell.show("clipboard") },
        { name: "Emoji", icon: "mood", find: "emoticon smiley", go: () => Shell.launcher(":") },
        { name: Night.on ? "Night light off" : "Night light", icon: "nightlight", find: "warm blue", stay: true, go: () => Night.toggle() },
        { name: "Shortcuts", icon: "keyboard", find: "keys help cheatsheet", go: () => Shell.cheatsheet() },
        { name: "Screens", icon: "desktop_windows", find: "monitor hdmi mirror display", go: () => Shell.show("displays") },
        { name: "Lock", icon: "lock", find: "screen away", go: () => Quickshell.execDetached(["loginctl", "lock-session"]) },
        { name: "Turn off or restart", icon: "power_settings_new", find: "shutdown shut down reboot power sleep suspend log out logout", go: () => Shell.show("session") }
    ]
    readonly property string q: find.text.trim().toLowerCase()
    function hit(x) { return Pages.hit(x, q); }
    readonly property var foundApps: q === "" ? apps : apps.filter(hit)
    readonly property var foundTools: q === "" ? tools : tools.filter(hit)
    readonly property var foundPages: q === "" ? [] : Pages.list.filter(hit)
    function start(x) { if (!x.stay) Shell.hub = false; const f = x.go; if (x.stay) f(); else Shell.later(f); }
    // the window is gone by then, so it takes the name along
    function page(id) { const shell = Shell; shell.hub = false; shell.later(() => shell.setUp(id)); }
    function first() { if (foundApps.length) start(foundApps[0]); else if (foundPages.length) page(foundPages[0].id); else if (foundTools.length) start(foundTools[0]); else shop(); }
    function shop() { const shell = Shell, words = find.text.trim(); shell.hub = false; shell.later(() => shell.shop(words)); }
    readonly property string hello: { const h = new Date().getHours(); return h < 5 ? "Still up?" : h < 11 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"; }

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: true
        Component.onCompleted: find.take()
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => {
            if (nav.press(ev)) return;
            if (ev.key === Qt.Key_Escape) { if (find.text) find.text = ""; else Shell.hub = false; ev.accepted = true; }
            else if (ev.text && ev.text > " " && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) { find.text += ev.text; find.take(); find.input.deselect(); find.input.cursorPosition = find.text.length; ev.accepted = true; }
        }
        Item {
            id: top
            x: 28; y: 22; width: parent.width - 56; height: 64
            Rara { id: ghost; y: 6; size: 50; mood: win.q !== "" && !win.foundApps.length && !win.foundTools.length && !win.foundPages.length ? "worry" : "happy" }
            Column {
                x: 68; anchors.verticalCenter: parent.verticalCenter
                Label { text: win.hello; bold: true; font.pixelSize: Theme.px(24) }
                Label { text: "Every room of the arcade, one door away"; color: Theme.dim }
            }
            Field { id: find; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 380; implicitHeight: 48; radius: 24; color: Theme.card; hint: "Search apps, tools and settings"; onSent: win.first(); input.Keys.onEscapePressed: { if (text) text = ""; else Shell.hub = false; } }
        }
        Flickable {
            id: flick
            x: 28; y: 102; width: parent.width - 56; height: parent.height - y
            clip: true; boundsBehavior: Flickable.StopAtBounds
            contentHeight: col.height + 28
            Column {
                id: col
                width: parent.width; spacing: 18
                Grid {
                    visible: win.foundApps.length > 0
                    columns: 4; spacing: 12
                    move: Transition { Anim { properties: "x,y" } }
                    Repeater {
                        model: ScriptModel { values: win.foundApps.map(a => a.id) }
                        Rectangle {
                            id: card
                            required property string modelData
                            required property int index
                            readonly property var a: win.apps.find(x => x.id === modelData)
                            width: (flick.width - 36) / 4; height: 148; radius: tap.pressed ? 40 : tap.containsMouse ? 34 : 26
                            color: Theme.card
                            Behavior on radius { Anim { type: Anim.FastSpatial } }
                            Enter { of: card; order: card.index; zoom: 0.8 }
                            Cookie { id: blob; x: 16; y: 16; width: 54; height: 54; bumps: card.a.petals; depth: 0.16; color: card.a.hot ? Theme.accent : Theme.selected
                                rotation: tap.containsMouse ? 90 : 0
                                Behavior on rotation { Anim { duration: 900 * Config.speed } } }
                            Icon { anchors.centerIn: blob; text: card.a.icon; size: 25; filled: true; color: card.a.hot ? Theme.accentText : Theme.selectedText }
                            Label { visible: text !== ""; x: 82; width: parent.width - 98; y: 22; height: 42; text: card.a.state ?? ""; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignRight; font.pixelSize: Theme.px(11); color: card.a.hot ? Theme.accent : Theme.dim }
                            Label { x: 18; y: 86; text: card.a.name; bold: true; font.pixelSize: Theme.px(16) }
                            Label { x: 18; y: 111; width: parent.width - 32; elide: Text.ElideRight; text: card.a.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                            StateLayer { id: tap; onClicked: win.start(card.a) }
                        }
                    }
                }
                Label { visible: win.foundPages.length > 0; leftPadding: 6; text: "Settings"; color: Theme.accent; bold: true }
                Flow {
                    visible: win.foundPages.length > 0
                    width: parent.width; spacing: 10
                    Repeater {
                        model: win.foundPages
                        Btn { required property var modelData; implicitHeight: 44; radius: 22; color: Theme.card; icon: modelData.icon; word: modelData.name; onClicked: win.page(modelData.id) }
                    }
                }
                Label { visible: win.foundTools.length > 0; leftPadding: 6; text: "Tools"; color: Theme.accent; bold: true }
                Flow {
                    visible: win.foundTools.length > 0
                    width: parent.width; spacing: 10
                    Repeater {
                        model: win.foundTools
                        Btn { required property var modelData; implicitHeight: 44; radius: 22; color: Theme.card; icon: modelData.icon; word: modelData.name; onClicked: win.start(modelData) }
                    }
                }
                Column {
                    visible: !win.foundApps.length && !win.foundTools.length && !win.foundPages.length; width: parent.width; topPadding: 130; spacing: 16
                    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Nothing here has that name. It may be an app, or a question"; color: Theme.dim }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                        Btn { implicitHeight: 44; radius: 22; main: true; icon: "storefront"; word: "Look in the Store"; onClicked: win.shop() }
                        Btn { implicitHeight: 44; radius: 22; color: Theme.card; icon: "apps"; word: "Your apps"; onClicked: { const shell = Shell, words = find.text.trim(); shell.hub = false; shell.later(() => shell.launcher(words)); } }
                        Btn { implicitHeight: 44; radius: 22; color: Theme.card; icon: "auto_awesome"; word: "Ask the Assistant"; onClicked: { const shell = Shell, words = find.text.trim(); shell.hub = false; shell.later(() => shell.help(words)); } }
                    }
                }
            }
        }
        Navigator { id: nav }
    }
}
