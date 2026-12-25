//@ pragma UseQApplication
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.modules.settings

// The installer with a window. install.sh starts it from a copy, waits for the answers and tells how far it is.
ShellRoot {
    id: root
    readonly property string dir: Quickshell.env("ARARYA_INSTALLER")
    property var info: ({ missing: 0, down: 0, nvim: "", hypr: false, emulator: 0, free: 0, again: false, care: null })
    FileView { path: root.dir + "/info.json"; blockLoading: true; onLoaded: { try { root.info = JSON.parse(text()); } catch (e) {} } }
    property var palettes: []
    FileView { path: Quickshell.shellPath("config/palettes.json"); blockLoading: true; onLoaded: root.palettes = JSON.parse(text()) }
    property var pick: ({ nvim: info.nvim !== "own", apps: true, firefox: true, emulator: false, ready: true, theme: "everblush", walls: [] })
    function set(k, v) { pick = Object.assign({}, pick, { [k]: v }); }
    property int page: 0
    property int last: 0
    function go(n) { last = page; page = Math.max(0, n); }
    // how far it is
    property string step: "Getting ready"
    property real part: 0
    property string state: ""            // work, done, fail
    property var log: []
    property var found: []               // what the check-up says at the end
    property int fine: 0
    readonly property bool checked: state === "done" && fine > 0
    Process {
        id: tail
        command: ["setpriv", "--pdeathsig", "TERM", "tail", "-n", "+1", "-F", root.dir + "/progress"]
        stdout: SplitParser {
            onRead: line => {
                const m = /^@(step|part|done|fail|checked|check) ?(.*)$/.exec(line);
                if (!m) { const l = line.replace(/\x1b\[[0-9;?]*[a-zA-Z]/g, "").trim(); if (l) { root.log = root.log.slice(-200).concat([l]); root.count(l); } return; }
                if (m[1] === "step") { const at = m[2].split(" ", 1)[0]; root.part = Number(at) / 100; root.step = m[2].slice(at.length + 1); }
                else if (m[1] === "check") { const at = m[2].split(" ", 1)[0], r = m[2].slice(at.length + 1), c = r.indexOf(": "); root.found = root.found.concat([{ bad: at === "fix", name: r.slice(0, c), note: r.slice(c + 2) }]); }
                else if (m[1] === "checked") root.fine = Number(m[2].split(" ")[0]);
                else if (m[1] === "done") { root.part = 1; root.state = "done"; }
                else { root.state = "fail"; root.step = m[2]; }
            }
        }
    }
    // pacman counts "(12/80) installing": between 8 and 70 percent
    function count(l) { const m = /^\((\d+)\/(\d+)\) (installing|upgrading)/.exec(l); if (m) part = Math.max(part, 0.3 + 0.4 * m[1] / m[2]); else if (/^\S+ downloading/.test(l)) part = Math.max(part, 0.1); }
    function start() { state = "work"; answer.exec(["sh", "-c", 'printf %s "$1" > "$2/answers.part" && mv "$2/answers.part" "$2/answers"', "sh", JSON.stringify(pick), dir]); tail.running = true; go(5); }
    Process { id: answer }
    Process { id: painter; function on(id) { exec(["python3", "-I", Quickshell.shellPath("scripts/palette.py"), "one", id, root.dir + "/colors.template", Quickshell.shellPath("colors.json")]); } }
    function human(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB"; }
    readonly property real size: info.down + (pick.emulator ? info.emulator : 0) + (pick.walls ?? []).reduce((n, w) => n + w.size, 0)

    readonly property var chapters: [
        { name: "Opening night", mood: "happy", words: "Psst, over here! Somebody left the key in the door of the old arcade. Come in. I am Rara. If you help me carry a few boxes, this place can be yours tonight." },
        { name: "Choose the machines", mood: "idle", words: "The bar, the launcher and all Ararya apps come along anyway. These are extra. You can add any of them later too." },
        { name: "Set the lights", mood: "idle", words: "Every sign, window and app takes this color. Try them, the lights here change with you." },
        { name: "Hang posters", mood: "idle", words: "The walls are bare. Take what you like, or none, there are more in the shell itself. The pictures belong to the people who made them." },
        { name: "Check the list", mood: "idle", words: "This is what I carry in, and what I put aside for you. Nothing of yours is thrown away." },
        { name: state === "done" ? "The lights are on" : state === "fail" ? "Something fell over" : "Carrying boxes", mood: state === "done" ? "happy" : state === "fail" ? "worry" : "work", words: state === "done" ? "There! Every machine hums. Log out, choose Hyprland, and I will show you around." : state === "fail" ? "Your own files are safe. The lines on the right say what happened. You can start me again, I go on where I stopped." : "You can watch, or get a cup of tea. I will be here." }]
    readonly property var now: chapters[page]

    FloatingWindow {
        id: win
        title: "Ararya Shell installer"
        color: Theme.base
        implicitWidth: 1040; implicitHeight: 680
        minimumSize: Qt.size(900, 600)
        onClosed: Qt.quit()
        component Switch: Rectangle {
            id: sw
            property string icon
            property string name
            property string note
            property bool on
            signal toggled()
            width: parent?.width ?? 0; height: 84; radius: on ? 30 : 20; color: on ? Theme.selected : Theme.card
            Behavior on color { CAnim {} }
            Behavior on radius { Anim { type: Anim.FastSpatial } }
            Icon { x: 24; anchors.verticalCenter: parent.verticalCenter; text: sw.icon; size: 28; filled: sw.on; color: sw.on ? Theme.selectedText : Theme.accent }
            Column { x: 72; width: parent.width - 160; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Label { text: sw.name; bold: true; font.pixelSize: Theme.px(15); color: sw.on ? Theme.selectedText : Theme.text }
                Label { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: sw.note; font.pixelSize: Theme.px(12); color: sw.on ? Theme.selectedText : Theme.dim } }
            Toggle { anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } on: sw.on; onToggled: sw.toggled() }
            StateLayer { z: -1; onClicked: sw.toggled() }
        }
        FocusScope {
            anchors.fill: parent; focus: true
            Keys.onReleased: ev => nav.release(ev)
            Keys.onPressed: ev => nav.press(ev)
            Rectangle {
                id: room
                width: 320; height: parent.height; color: Theme.card; clip: true
                Repeater {
                    model: 24
                    Rectangle {
                        id: star
                        required property int index
                        function rand(n) { const v = Math.sin((index + 1) * 12.9898 + n * 78.233) * 43758.5453; return v - Math.floor(v); }
                        x: 8 + rand(2) * 304; y: 12 + rand(3) * 420; width: index % 5 === 0 ? 4 : 2; height: width; radius: 1; color: index % 7 === 0 ? Theme.accent : Theme.variant
                        SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { from: 0.15; to: 0.8; duration: 1500 + star.rand(1) * 2200 } NumberAnimation { to: 0.15; duration: 1500 + star.rand(1) * 2200 } }
                    }
                }
                // the machines come on one by one while it installs
                Row {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } spacing: 12
                    Repeater {
                        model: 4
                        Rectangle {
                            id: cab
                            required property int index
                            readonly property bool lit: root.part >= (index + 1) / 4
                            width: 66; height: 118 + (index % 2) * 14; radius: 10; bottomLeftRadius: 0; bottomRightRadius: 0; color: Theme.surface; anchors.bottom: parent.bottom
                            Rectangle { x: 9; y: 12; width: 48; height: 36; radius: 5; color: cab.lit ? [Theme.accent, Theme.accent2, Theme.critical, Theme.accent][cab.index] : Theme.base; Behavior on color { ColorAnimation { duration: 900 } } }
                            Rectangle { x: 14; y: 60; width: 8; height: 8; radius: 4; color: cab.lit ? Theme.accent : Theme.dim }
                        }
                    }
                }
                Rectangle {
                    id: talk
                    x: 24; y: 60; width: parent.width - 48; height: line.implicitHeight + 36; radius: 24; color: Theme.base
                    Behavior on height { Anim {} }
                    Label { id: line; x: 20; y: 18; width: parent.width - 40; wrapMode: Text.WordWrap; lineHeight: 1.2; font.pixelSize: Theme.px(14); text: root.now.words }
                    Rectangle { x: 108; y: parent.height - 9; width: 18; height: 18; rotation: 45; radius: 3; color: parent.color }
                }
                Rara { x: 90; size: 136; y: Math.max(talk.y + talk.height + 34, 320); mood: root.now.mood; look: Qt.point(0.7, 0); Behavior on y { Anim {} } }
            }
            Label { id: head; x: 356; y: 30; text: root.now.name; bold: true; font.pixelSize: Theme.px(28); Enter { id: titleIn; of: head; dx: -24; dy: 0; zoom: 1 } }
            Loader {
                id: stage
                x: 356; y: 88; width: parent.width - x - 36; height: parent.height - y - 92
                sourceComponent: [hello, extras, lights, posters, check, work][root.page]
                onLoaded: { stageIn.dx = root.page >= root.last ? 70 : -70; stageIn.go(); titleIn.go(); }
                Enter { id: stageIn; of: stage; when: false; dy: 0; zoom: 1 }
            }
            Row {
                visible: root.page < 5
                anchors { left: parent.left; leftMargin: 362; bottom: parent.bottom; bottomMargin: 42 } spacing: 12
                Repeater { model: 5; Rectangle { required property int index; width: index === root.page ? 26 : 8; height: 8; radius: 4; color: index === root.page ? Theme.accent : index < root.page ? Theme.selected : Theme.surface; Behavior on width { Anim { type: Anim.FastSpatial } } } }
            }
            Row {
                anchors { right: parent.right; rightMargin: 36; bottom: parent.bottom; bottomMargin: 26 } spacing: 10
                Btn { visible: root.page > 0 && root.page < 5; implicitHeight: 44; radius: 22; word: "Back"; onClicked: root.go(root.page - 1) }
                Btn { visible: root.page === 0; implicitHeight: 44; radius: 22; word: "Not now"; onClicked: Qt.quit() }
                Btn { visible: root.page < 5; implicitHeight: 44; radius: 22; main: true; icon: root.page === 4 ? "download" : ""; word: root.page === 0 ? "Take the key" : root.page === 4 ? "Install" : root.page === 3 && !root.pick.walls.length ? "No posters" : "Next"; onClicked: root.page === 4 ? root.start() : root.go(root.page + 1) }
                Btn { visible: root.state === "done" || root.state === "fail"; implicitHeight: 44; radius: 22; main: true; word: "Close"; onClicked: Qt.quit() }
            }
            Navigator { id: nav; eager: false }
        }
        Component {
            id: hello
            Item {
                Column {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -20 } spacing: 26
                    Column { spacing: 2
                        Label { text: "ARARYA"; bold: true; color: Theme.accent; font { pixelSize: Theme.px(78); letterSpacing: 6 } }
                        Label { text: "An arcade after closing time"; color: Theme.variant; font.pixelSize: Theme.px(19) } }
                    Repeater {
                        model: [["dashboard", "A desktop for Hyprland that moves and breathes"], ["apps", "Settings, Fonts, Disks, Updates, Backup and more, all in one style"], ["inventory_2", root.info.again ? "It is here already: this brings the newest version" : "What it replaces goes into a backup folder first"]]
                        Row {
                            id: fact
                            required property var modelData
                            required property int index
                            spacing: 14
                            Enter { of: fact; order: 5 + fact.index * 2; dx: 40; dy: 0 }
                            Rectangle { width: 40; height: 40; radius: 14; color: Theme.card; Icon { anchors.centerIn: parent; text: fact.modelData[0]; size: 20; color: Theme.accent } }
                            Label { height: 40; verticalAlignment: Text.AlignVCenter; text: fact.modelData[1]; font.pixelSize: Theme.px(15) }
                        }
                    }
                }
            }
        }
        Component {
            id: extras
            Column {
                spacing: 12
                Switch { icon: "code_blocks"; name: "Neovim for web development"; note: root.info.nvim === "own" ? "You have your own setup. Turn this on to replace it; yours goes to the backup" : "Language servers, formatting, tests and debugging, in the colors of the shell"; on: root.pick.nvim; onToggled: root.set("nvim", !on) }
                Switch { icon: "public"; name: "Firefox and VLC"; note: "Browser and video player, as defaults"; on: root.pick.apps; onToggled: root.set("apps", !on) }
                Switch { icon: "format_paint"; name: "Firefox in the style of the shell"; note: "Its colors, no ads or widgets, and DNS from Cloudflare. Your bookmarks and add-ons stay"; on: root.pick.firefox; onToggled: root.set("firefox", !on) }
                Switch { visible: root.info.care !== null; icon: "stethoscope"; name: "Get the computer ready"; note: root.info.care?.length ? "Turns on what the check-up would miss: " + root.info.care.join(", ") : "Everything the check-up looks for is on already"; on: root.pick.ready; onToggled: root.set("ready", !on) }
                Switch { icon: "developer_board"; name: "Machines for Ararya Emulator"; note: "QEMU, to run Windows or another Linux in a window" + (root.info.emulator ? `. ${root.human(root.info.emulator)}` : ""); on: root.pick.emulator; onToggled: root.set("emulator", !on) }
            }
        }
        Component {
            id: lights
            Flickable {
                id: lf
                clip: true; contentHeight: grid.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                Grid {
                    id: grid
                    width: lf.width; columns: 3; spacing: 12
                    Repeater {
                        model: root.palettes
                        Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property bool on: root.pick.theme === modelData.id
                            width: (grid.width - 24) / 3; height: 88; radius: on ? 30 : 18; color: modelData.bg
                            border { width: on ? 3 : 1; color: on ? Theme.accent : Theme.line }
                            Behavior on radius { Anim { type: Anim.FastSpatial } }
                            Enter { of: tile; order: tile.index; dy: 24; zoom: 0.9 }
                            Row { x: 16; y: 18; spacing: -5
                                Repeater { model: [tile.modelData.accent, tile.modelData.accent2, tile.modelData.accent3, tile.modelData.green, tile.modelData.red]
                                    Rectangle { required property color modelData; width: 23; height: 23; radius: 12; color: modelData; border { width: 2; color: tile.color } } } }
                            Label { x: 16; y: 53; width: parent.width - 28; elide: Text.ElideRight; text: tile.modelData.name; bold: tile.on; color: tile.modelData.text }
                            StateLayer { tint: tile.modelData.text; onClicked: { root.set("theme", tile.modelData.id); painter.on(tile.modelData.id); } }
                        }
                    }
                }
            }
        }
        Component {
            id: posters
            Item {
                id: bank
                property var rows: []
                property string trouble: ""
                property var small: ({})
                property var asked: ({})
                Process { running: true; command: ["python3", "-I", Quickshell.shellPath("scripts/walls.py"), "catalog"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (Array.isArray(d)) bank.rows = d; else bank.trouble = d.error; } catch (e) {} } } }
                Process { id: peek; running: true; stdinEnabled: true; command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", Quickshell.shellPath("scripts/walls.py"), "thumbs"]; stdout: SplitParser { onRead: line => { try { const r = JSON.parse(line); bank.small = Object.assign({}, bank.small, { [r.path]: r.small }); } catch (e) {} } } }
                function want(p) { if (asked[p]) return; asked[p] = true; peek.write(p + "\n"); }
                Label { text: root.pick.walls.length ? `${root.pick.walls.length} chosen, ${root.human(root.pick.walls.reduce((n, w) => n + w.size, 0))}` : "From JaKooLit's Wallpaper-Bank. Only what you choose is downloaded"; color: Theme.dim }
                GridView {
                    id: gv
                    y: 30; width: parent.width; height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds
                    cellWidth: width / 3; cellHeight: cellWidth * 9 / 16; model: bank.rows; cacheBuffer: 0
                    delegate: Item {
                        id: pic
                        required property var modelData
                        readonly property bool on: root.pick.walls.some(w => w.path === modelData.path)
                        width: gv.cellWidth; height: gv.cellHeight
                        Component.onCompleted: bank.want(modelData.path)
                        Rectangle { anchors { fill: parent; margins: 6 } radius: 16; color: Theme.card; border { width: pic.on ? 3 : 0; color: Theme.accent }
                            Image { id: im; anchors { fill: parent; margins: pic.on ? 6 : 0 } source: bank.small[pic.modelData.path] ? "file://" + bank.small[pic.modelData.path] : ""; sourceSize.width: 400; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                Behavior on anchors.margins { Anim { type: Anim.FastSpatial } }
                                layer.enabled: true; layer.effect: MultiEffect { maskEnabled: true; maskSource: hole; maskThresholdMin: 0.5; maskSpreadAtMin: 1 } }
                            Rectangle { id: hole; anchors.fill: im; radius: 14; visible: false; layer.enabled: true }
                            Rectangle { visible: pic.on; anchors { right: parent.right; top: parent.top; margins: 12 } width: 28; height: 28; radius: 14; color: Theme.accent; Icon { anchors.centerIn: parent; text: "check"; size: 17; color: Theme.accentText } }
                            StateLayer { onClicked: root.set("walls", pic.on ? root.pick.walls.filter(w => w.path !== pic.modelData.path) : root.pick.walls.concat([{ path: pic.modelData.path, size: pic.modelData.size }])) }
                        }
                    }
                }
                Label { anchors.centerIn: parent; visible: !bank.rows.length; text: bank.trouble || "Looking what is there"; color: Theme.dim }
            }
        }
        Component {
            id: check
            Column {
                spacing: 12
                Repeater {
                    model: [
                        ["download", root.info.missing ? `${root.info.missing} packages` : "No new packages for the shell", (root.size > 0 ? `About ${root.human(root.size)} to download` : "Everything it needs is here already") + `, ${root.human(root.info.free)} free on the disk`],
                        ["palette", root.palettes.find(p => p.id === root.pick.theme)?.name ?? "", "For the shell, terminal, GTK and Qt apps, Neovim and Firefox"],
                        ["extension", [root.pick.nvim ? "Neovim" : "", root.pick.apps ? "Firefox and VLC" : "", root.pick.firefox ? "Firefox style" : "", root.pick.emulator ? "Emulator" : "", root.pick.ready && root.info.care?.length ? "Computer ready" : ""].filter(x => x).join(", ") || "No extras", root.pick.walls.length ? `And ${root.pick.walls.length} wallpaper${root.pick.walls.length === 1 ? "" : "s"}` : "No wallpapers"],
                        ["inventory_2", root.info.hypr && !root.info.again ? "Your Hyprland config goes to the backup" : "Files you changed yourself stay", "Backups are in ~/.local/share/ararya"]]
                    Rectangle {
                        id: item
                        required property var modelData
                        required property int index
                        width: parent.width; height: 84; radius: 24; color: Theme.card
                        Enter { of: item; order: item.index; dy: 30 }
                        Icon { x: 24; anchors.verticalCenter: parent.verticalCenter; text: item.modelData[0]; size: 28; color: Theme.accent }
                        Column { x: 72; width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                            Label { width: parent.width; elide: Text.ElideRight; text: item.modelData[1]; bold: true; font.pixelSize: Theme.px(15) }
                            Label { width: parent.width; elide: Text.ElideRight; text: item.modelData[2]; color: Theme.dim } }
                    }
                }
            }
        }
        Component {
            id: work
            Column {
                id: wk
                spacing: 18
                Label { width: parent.width; wrapMode: Text.WordWrap; text: root.state === "done" ? "Finished" : root.step; font.pixelSize: Theme.px(16); color: root.state === "fail" ? Theme.critical : Theme.text }
                // Pac-Man eats the bar
                Item {
                    width: parent.width; height: 34
                    Repeater { model: Math.floor(wk.width / 22); Rectangle { required property int index; x: index * 22 + 8; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: Theme.variant; visible: x > pac.x + 24 } }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, pac.x + 4); height: 10; radius: 5; color: Theme.selected }
                    Canvas {
                        id: pac
                        width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter
                        x: root.part * (parent.width - 32); Behavior on x { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
                        property real jaw: 0.2
                        property color tone: root.state === "fail" ? Theme.critical : Theme.accent
                        onJawChanged: requestPaint(); onToneChanged: requestPaint()
                        SequentialAnimation on jaw { running: root.state === "work"; loops: Animation.Infinite; NumberAnimation { to: 0.02; duration: 150 } NumberAnimation { to: 0.24; duration: 150 } }
                        onPaint: { const c = getContext("2d"); c.reset(); c.fillStyle = tone; c.beginPath(); c.moveTo(16, 16); c.arc(16, 16, 15, Math.PI * jaw, Math.PI * (2 - jaw)); c.closePath(); c.fill(); }
                    }
                }
                Rectangle {
                    width: parent.width; height: wk.parent ? Math.max(120, wk.parent.height - y) : 300; radius: 24; color: Theme.card
                    ListView {
                        id: lines
                        visible: !root.checked
                        anchors { fill: parent; margins: 18 } clip: true; model: root.log; boundsBehavior: Flickable.StopAtBounds
                        onCountChanged: Qt.callLater(positionViewAtEnd)
                        delegate: Text { required property string modelData; width: ListView.view.width; wrapMode: Text.WrapAnywhere; text: modelData; textFormat: Text.PlainText; color: Theme.dim; font { family: Config.s.termFont; pixelSize: 12 } }
                    }
                    // the check-up, once it is done
                    Row {
                        id: verdict
                        visible: root.checked; x: 22; y: 20; spacing: 14
                        Rectangle { width: 44; height: 44; radius: root.found.some(f => f.bad) ? 22 : 15; color: root.found.some(f => f.bad) ? Theme.critical : Theme.accent; Icon { anchors.centerIn: parent; text: root.found.length ? "stethoscope" : "check"; size: 24; color: Theme.accentText } }
                        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Label { text: root.found.length ? `${root.fine} checks are fine, ${root.found.length} to look at` : `All ${root.fine} checks are fine`; bold: true; font.pixelSize: Theme.px(15) }
                            Label { text: root.found.length ? "Repair them after you log in, in Settings, Check-up, or with: ararya doctor fix" : "Sound and screen sharing are checked in the desktop: ararya doctor"; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                    }
                    ListView {
                        visible: root.checked; clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
                        anchors { fill: parent; margins: 18; topMargin: 82 } model: root.found
                        delegate: Rectangle {
                            id: one
                            required property var modelData
                            width: ListView.view.width; height: words.implicitHeight + 24; radius: 16; color: Theme.surface
                            Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: one.modelData.bad ? "error" : "info"; size: 22; color: one.modelData.bad ? Theme.critical : Theme.accent }
                            Column { id: words; x: 52; width: parent.width - 68; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Label { width: parent.width; elide: Text.ElideRight; text: one.modelData.name; bold: true }
                                Label { width: parent.width; wrapMode: Text.WordWrap; text: one.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                        }
                    }
                }
            }
        }
    }
}
