import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.settings
import qs.modules.runner

// The first night: Rara shows the new owner around the arcade. Runs once, and again from Settings.
FloatingWindow {
    id: win
    title: "Welcome to Ararya Shell"
    color: Theme.base
    property size fit: Shell.room(1000, 660)
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit
    property int page: 0
    property int last: 0
    function leave() { Config.s.welcome = false; Shell.welcome = false; }
    onClosed: leave()
    function go(n) { if (n < 0 || n === page) return; if (n >= chapters.length) { leave(); return; } last = page; page = n; }
    // the music player is offered to those who do not have it
    property bool offer: false
    property bool music_: false             // it is there now
    readonly property string riflay: Quickshell.shellPath("scripts/riflay.sh")
    Process { id: look; running: true; command: [win.riflay, "have"]; onExited: code => { win.music_ = code === 0; if (code === 1) win.offer = true; } }
    Timer { interval: 2000; repeat: true; running: win.offer && !win.music_ && win.now.body === music; onTriggered: look.running = true }
    readonly property var chapters: [
        { name: "Closing time", mood: "happy", body: intro, words: "Oh, you are here! The last visitor just left. The machines are still on, and the lights hum a little. I am Rara, I look after this arcade at night. It is yours now. Shall I show you around?" },
        { name: "Set the lights", mood: "idle", body: lights, words: "First, the lights. Every sign, every window and every app takes the color you choose. Try a few, I will wait." },
        { name: "Hang a poster", mood: "idle", body: posters, words: "This wall is a bit bare. Hang something up. If you chose the colors of the wallpaper, the lights follow it." },
        { name: "Paint the signs", mood: "work", body: signs, words: "Now the lettering. The big signs use one font, the terminal uses another. I have my paint ready." },
        { name: "Learn the buttons", mood: "idle", body: keys, words: "Every machine has buttons. These are the ones I use all night. Forget one? Super and K shows them all." },
        ...(offer ? [{ name: "Put on some music", mood: "happy", body: music, words: "It is a little quiet in here, is it not? The jukebox in the corner is called Riflay. The same person built it. Take it with you if you like, or leave it, the arcade runs without it too." }] : []),
        { name: "Bring your own games", mood: "idle", body: ways, words: "Visitors bring things from other arcades: Windows, Android, even a Mac. I can teach our machines to open them with a double click. All of it is off. Turn on what you use, leave the rest, and nothing is fetched before you say so." },
        { name: "Press start", mood: "happy", body: ready, words: "That is all. I will be in the corners: saving the game before updates, watching the power room, and eating dots on the way to your next workspace. Good night, and have fun!" }]
    readonly property var now: chapters[page]

    FocusScope {
        anchors.fill: parent; focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => { if (nav.press(ev)) return; if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Return) win.go(win.page + 1); else if (ev.key === Qt.Key_Left) win.go(win.page - 1); else if (ev.key === Qt.Key_Escape) win.leave(); else return; ev.accepted = true; }

        // the room: a night sky with slow stars, and Rara in it
        Rectangle {
            id: room
            width: 330; height: parent.height; color: Theme.card; clip: true
            Repeater {
                model: 26
                Rectangle {
                    id: star
                    required property int index
                    readonly property real seed: rand(1)
                    function rand(n) { const v = Math.sin((index + 1) * 12.9898 + n * 78.233) * 43758.5453; return v - Math.floor(v); }
                    x: 8 + rand(2) * 314; y: 12 + rand(3) * 420
                    width: index % 5 === 0 ? 4 : 2; height: width; radius: 1; color: index % 7 === 0 ? Theme.accent : Theme.variant
                    SequentialAnimation on opacity { running: !Config.calm; loops: Animation.Infinite; NumberAnimation { from: 0.15; to: 0.8; duration: 1400 + star.seed * 2200; easing.type: Easing.InOutSine } NumberAnimation { to: 0.15; duration: 1400 + star.seed * 2200; easing.type: Easing.InOutSine } }
                }
            }
            // a row of machines in the back, screens glowing
            Row {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } spacing: 14
                Repeater {
                    model: 4
                    Rectangle {
                        id: cab
                        required property int index
                        width: 66; height: 118 + (index % 2) * 14; radius: 10; bottomLeftRadius: 0; bottomRightRadius: 0; color: Theme.surface; anchors.bottom: parent.bottom
                        Rectangle { x: 9; y: 12; width: 48; height: 36; radius: 5; color: [Theme.accent, Theme.accent2, Theme.critical, Theme.accent][cab.index]; Behavior on color { CAnim {} }
                            SequentialAnimation on opacity { running: !Config.calm; loops: Animation.Infinite; NumberAnimation { from: 0.35; to: 0.75; duration: 900 + cab.index * 370 } NumberAnimation { to: 0.35; duration: 1100 + cab.index * 290 } } }
                        Rectangle { x: 14; y: 60; width: 8; height: 8; radius: 4; color: Theme.dim }
                        Rectangle { x: 38; y: 60; width: 6; height: 6; radius: 3; color: Theme.critical }
                        Rectangle { x: 47; y: 60; width: 6; height: 6; radius: 3; color: Theme.accent }
                    }
                }
            }
            Rectangle {      // speech
                id: talk
                x: 24; y: 70; width: parent.width - 48; height: line.height + 36; radius: 24; color: Theme.base
                Label { id: line; x: 20; y: 18; width: parent.width - 40; height: ghostly.implicitHeight; wrapMode: Text.WordWrap; lineHeight: 1.2; font.pixelSize: Theme.px(14); text: ""
                    property string all: win.now.words
                    property int n: 0
                    onAllChanged: { n = 0; type.restart(); }
                    Component.onCompleted: type.start()
                    onNChanged: text = all.slice(0, n)
                    Timer { id: type; interval: 18; repeat: true; onTriggered: { if (Config.speed === 0) line.n = line.all.length; else line.n += 1; if (line.n >= line.all.length) stop(); } }
                }
                Label { id: ghostly; visible: false; width: line.width; wrapMode: Text.WordWrap; lineHeight: 1.2; font.pixelSize: Theme.px(14); text: win.now.words }
                Behavior on height { Anim {} }
                Rectangle { x: 118; y: parent.height - 9; width: 18; height: 18; rotation: 45; radius: 3; color: parent.color }
                MouseArea { anchors.fill: parent; onClicked: line.n = line.all.length }
            }
            Rara {
                id: her
                x: 95; size: 140; y: Math.max(talk.y + talk.height + 34, 330)
                mood: type.running && win.now.mood !== "happy" ? "idle" : win.now.mood
                look: Qt.point(hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.x - 165) / 260)) : 0.7, hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.y - y - 60) / 260)) : 0)
                Behavior on y { Anim {} }
            }
        }
        HoverHandler { id: hover }
        Navigator { id: nav; eager: false }

        Label { id: head; x: 366; y: 34; text: win.now.name; bold: true; font.pixelSize: Theme.px(28); Enter { id: titleIn; of: head; dx: -24; dy: 0; zoom: 1 } }
        Loader {
            id: stage
            x: 366; y: 92; width: parent.width - x - 36; height: parent.height - y - 96
            sourceComponent: win.now.body
            onLoaded: { stageIn.dx = win.page >= win.last ? 70 : -70; stageIn.go(); titleIn.go(); }
            layer.enabled: stageIn.running && stageIn.p < 0.9
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: Math.max(0, 0.9 - stageIn.p) }
            Enter { id: stageIn; of: stage; when: false; dy: 0; zoom: 1 }
        }

        // Pac-Man eats his way through the chapters
        Item {
            id: path
            x: 372; anchors { bottom: parent.bottom; bottomMargin: 38 } width: (win.chapters.length - 1) * 34; height: 24
            Repeater {
                model: win.chapters.length
                Rectangle {
                    required property int index
                    x: index * 34 + 8; anchors.verticalCenter: parent.verticalCenter
                    width: index === win.chapters.length - 1 ? 12 : 7; height: width; radius: width / 2
                    color: Theme.variant; opacity: index > win.page ? 1 : 0
                    Behavior on opacity { Anim { type: Anim.Effects } }
                    MouseArea { anchors { fill: parent; margins: -10 } onClicked: win.go(index) }
                }
            }
            Canvas {
                id: pac
                width: 24; height: 24
                x: win.page * 34; Behavior on x { NumberAnimation { duration: 420 * Config.speed; easing.type: Easing.InOutCubic } }
                property real jaw: 0.2
                property color tone: Theme.accent
                onJawChanged: requestPaint(); onToneChanged: requestPaint()
                SequentialAnimation on jaw { running: !Config.calm; loops: Animation.Infinite; NumberAnimation { to: 0.02; duration: 150 } NumberAnimation { to: 0.24; duration: 150 } }
                onPaint: { const c = getContext("2d"); c.reset(); c.fillStyle = tone; c.beginPath(); c.moveTo(12, 12); c.arc(12, 12, 11, Math.PI * jaw, Math.PI * (2 - jaw)); c.closePath(); c.fill(); }
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: 36; bottom: parent.bottom; bottomMargin: 28 } spacing: 10
            Btn { visible: win.page > 0; implicitHeight: 44; radius: 22; word: "Back"; onClicked: win.go(win.page - 1) }
            Btn { visible: win.page === 0; implicitHeight: 44; radius: 22; word: "Skip the tour"; onClicked: win.leave() }
            Btn { implicitHeight: 44; radius: 22; main: true; icon: win.page === win.chapters.length - 1 ? "play_arrow" : ""; word: win.page === 0 ? "Show me around" : win.page === win.chapters.length - 1 ? "Start" : "Next"; onClicked: win.go(win.page + 1) }
        }
    }

    Component {
        id: intro
        Item {
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -20 } spacing: 26
                Column {
                    spacing: 2
                    Label { text: "ARARYA"; bold: true; color: Theme.accent; font { pixelSize: Theme.px(78); letterSpacing: 6 } }
                    Label { text: "An arcade after closing time"; color: Theme.variant; font.pixelSize: Theme.px(19) }
                }
                Repeater {
                    model: [["light_mode", "Lights, posters and lettering, the way you like them"], ["save", "A save point before every update"], ["stadia_controller", "Windows in a machine of its own, if you need it"]]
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
        id: lights
        Flickable {
            id: lf
            clip: true; contentHeight: grid.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: grid
                width: lf.width; columns: 3; spacing: 12
                Repeater {
                    model: [{ id: "wallpaper", name: "From wallpaper" }, ...Wallpapers.palettes]
                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool wall: modelData.id === "wallpaper"
                        readonly property bool on: Config.s.palette === modelData.id
                        width: (grid.width - 24) / 3; height: 88; radius: on ? 30 : 18
                        color: wall ? Theme.surface : modelData.bg
                        border { width: on ? 3 : 1; color: on ? Theme.accent : Theme.line }
                        Behavior on radius { Anim { type: Anim.FastSpatial } }
                        Enter { of: tile; order: tile.index; dy: 24; zoom: 0.9; tilt: -30 }
                        Row { x: 16; y: 18; spacing: -5
                            Repeater { model: tile.wall ? [Theme.accent, Theme.accent2, Theme.selected, Theme.variant] : [tile.modelData.accent, tile.modelData.accent2, tile.modelData.accent3, tile.modelData.green, tile.modelData.red]
                                Rectangle { required property color modelData; width: 23; height: 23; radius: 12; color: modelData; border { width: 2; color: tile.color } } } }
                        Label { x: 16; y: 53; width: parent.width - 28; elide: Text.ElideRight; text: tile.modelData.name; bold: tile.on; color: tile.wall ? Theme.text : tile.modelData.text }
                        StateLayer { tint: tile.wall ? Theme.text : tile.modelData.text; onClicked: if (!tile.on && (!tile.wall || Wallpapers.current)) Wallpapers.theme(tile.modelData.id) }
                    }
                }
            }
        }
    }
    Component {
        id: posters
        GridView {
            id: wall
            clip: true; boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / 2; cellHeight: cellWidth * 9 / 16
            model: Wallpapers.files
            Component.onCompleted: Wallpapers.refresh()
            delegate: Item {
                id: pic
                required property string modelData
                required property int index
                readonly property bool on: modelData === Wallpapers.current
                width: wall.cellWidth; height: wall.cellHeight
                Enter { of: pic; order: pic.index; dy: 40; tilt: -20 }
                ClippingRectangle { id: frame; anchors { fill: parent; margins: pic.on ? 10 : 6 } radius: pic.on ? 28 : 18; color: Theme.surface
                    Behavior on anchors.margins { Anim { type: Anim.FastSpatial } } Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Image { anchors.fill: parent; source: Wallpapers.url(Wallpapers.small(pic.modelData)); sourceSize: Qt.size(560, 315); fillMode: Image.PreserveAspectCrop; asynchronous: true } }
                Rectangle { anchors { fill: frame; margins: -4 } visible: pic.on; radius: 31; color: "transparent"; border { width: 3; color: Theme.accent } }
                MouseArea { readonly property bool navStop: true; readonly property int navRadius: 22; function press() { clicked(null); } anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wallpapers.apply(pic.modelData) }
            }
            Label { visible: wall.count === 0; anchors.centerIn: parent; horizontalAlignment: Text.AlignHCenter; text: "No pictures yet"; color: Theme.dim }
            footer: Item { width: wall.width; height: 74; Btn { anchors.centerIn: parent; implicitHeight: 44; radius: 22; icon: "travel_explore"; word: "Choose more to download"; onClicked: { Shell.wallsPage = 1; Shell.walls = true; } } }
            Connections { target: Shell; function onWallsChanged() { Wallpapers.refresh(); } }
        }
    }
    Component {
        id: signs
        Column {
            spacing: 22
            component Pick: Column {
                id: pick
                property string key
                property string title
                property string sample
                property var fonts: []
                readonly property var have: { const all = Qt.fontFamilies(); const l = fonts.filter(f => all.indexOf(f) >= 0); return l.indexOf(Config.s[key]) < 0 ? [Config.s[key], ...l] : l; }
                width: parent.width; spacing: 10
                Label { text: pick.title; color: Theme.accent; bold: true }
                Rectangle { width: parent.width; height: 86; radius: 22; color: Theme.card; clip: true
                    Label { x: 22; anchors.verticalCenter: parent.verticalCenter; text: pick.sample; font { family: Config.s[pick.key]; pixelSize: 26 } } }
                Flow { width: parent.width; spacing: 8
                    Repeater { model: pick.have
                        Rectangle {
                            id: f
                            required property string modelData
                            readonly property bool on: Config.s[pick.key] === modelData
                            width: fl.implicitWidth + 30; height: 38; radius: on ? 19 : 13; color: on ? Theme.accent : Theme.surface
                            Behavior on radius { Anim { type: Anim.FastSpatial } } Behavior on color { CAnim {} }
                            Label { id: fl; anchors.centerIn: parent; text: f.modelData.replace(" Nerd Font", "").replace(/^AnnotationM$/, "Annotation Mono"); color: f.on ? Theme.accentText : Theme.text; font { family: f.modelData; pixelSize: 14 } }
                            StateLayer { onClicked: Config.s[pick.key] = f.modelData }
                        } } }
            }
            Pick { key: "font"; title: "Signs and menus"; sample: "Insert coin, player one"; fonts: ["Space Grotesk", "Inter", "Roboto", "Noto Sans", "Adwaita Sans", "Cantarell"] }
            Pick { key: "termFont"; title: "Terminal and editor"; sample: "$ echo \"ready\"  != -> 0O 1lI"; fonts: ["Iosevka Nerd Font", "JetBrainsMono Nerd Font", "AnnotationM Nerd Font", "Annotation Mono", "FiraCode Nerd Font", "CaskaydiaCove Nerd Font"] }
            Label { text: "All your other fonts are in Settings, under Appearance"; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
    }
    Component {
        id: keys
        Grid {
            id: board
            columns: 2; columnSpacing: 14; rowSpacing: 10
            Repeater {
                model: [["Super", "Launcher"], ["Super Enter", "Terminal"], ["Super Tab", "All workspaces"], ["Super 1\u20139", "Go to a workspace"], ["Super Q", "Close a window"], ["Super F", "Float a window, or not"], ["Super V", "Clipboard"], ["Super Shift S", "Screenshot"], ["Super Shift R", "Record the screen"], ["Super W", "Wallpapers"], ["Super I", "Settings"], ["Super K", "Every shortcut"]]
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: (board.width - 14) / 2; height: 64; radius: 18; color: Theme.card
                    Enter { of: row; order: row.index; dy: 26 }
                    Row {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                        Repeater { model: row.modelData[0].split(" ")
                            Rectangle { required property string modelData; width: Math.max(32, cap.implicitWidth + 16); height: 32; radius: 9; color: Theme.line
                                Rectangle { width: parent.width; height: 29; radius: 9; color: Theme.surface; Label { id: cap; anchors.centerIn: parent; text: parent.parent.modelData; bold: true; font.pixelSize: Theme.px(11) } } } }
                    }
                    Label { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: row.modelData[1]; color: Theme.variant; font.pixelSize: Theme.px(12) }
                }
            }
        }
    }
    Component {
        id: music
        Item {
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -14 } spacing: 22
                Row {
                    spacing: 20
                    Rectangle { width: 84; height: 84; radius: 28; color: Theme.accent; Icon { anchors.centerIn: parent; text: "library_music"; size: 42; filled: true; color: Theme.accentText } }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { text: "Riflay"; bold: true; font.pixelSize: Theme.px(34) }
                        Label { text: "A free and open music player"; color: Theme.variant; font.pixelSize: Theme.px(14) }
                    }
                }
                Repeater {
                    model: [["queue_music", "Your own files and YouTube Music in one library"], ["lyrics", "Lyrics that move along with the song"], ["graphic_eq", "FLAC and other lossless music"], ["dashboard", "Play, shuffle, repeat and seek from the dashboard, Super and D"]]
                    Row {
                        id: fact
                        required property var modelData
                        required property int index
                        spacing: 14
                        Enter { of: fact; order: 2 + fact.index * 2; dx: 40; dy: 0 }
                        Rectangle { width: 40; height: 40; radius: 14; color: Theme.card; Icon { anchors.centerIn: parent; text: fact.modelData[0]; size: 20; color: Theme.accent } }
                        Label { height: 40; verticalAlignment: Text.AlignVCenter; text: fact.modelData[1]; font.pixelSize: Theme.px(15) }
                    }
                }
                Row {
                    spacing: 10
                    Btn { implicitHeight: 44; radius: 22; main: !win.music_; icon: win.music_ ? "play_arrow" : "download"; word: win.music_ ? "Open Riflay" : "Get Riflay"
                        onClicked: if (win.music_) Quickshell.execDetached(["riflay"]); else Jobs.run("Riflay", [win.riflay, "install"], { only: ["pacman"] }) }
                    Btn { implicitHeight: 44; radius: 22; icon: "open_in_new"; word: "Read about it"; onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/Araryarch67/Riflay"]) }
                }
                Label { width: parent.width; wrapMode: Text.WordWrap; text: win.music_ ? "It is installed, and in the launcher" : "About 45 MB from GitHub. You see every step below"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                JobStrip { width: parent.width }
            }
        }
    }
    Component {
        id: ways
        Item {
            Flickable {
                anchors { fill: parent; bottomMargin: jobs.visible ? jobs.height + 10 : 0 } clip: true; contentHeight: shelf.height; boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: shelf
                    width: parent.width; spacing: 10
                    Repeater { model: Ways.list; WayCard { id: card; required property var modelData; required property int index; way: modelData.id; Enter { of: card; order: card.index * 2; dx: 40; dy: 0 } } }
                    Label { width: parent.width; leftPadding: 18; wrapMode: Text.WordWrap; text: "Ararya Runner has these too, whenever you change your mind"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
            }
            JobStrip { id: jobs; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
        }
    }
    Component {
        id: ready
        Column {
            spacing: 10
            Repeater {
                model: [
                    { icon: "history", name: "Save before every update", note: "Snapshots to go back to, in Ararya Restore", run: () => { Shell.updatesPage = 1; Shell.updates = true; } },
                    { icon: "keyboard", name: "Change the buttons", note: "Every shortcut can be yours, in Settings", run: () => { Shell.setUp("shortcuts"); } },
                    { icon: "lock", name: "Pick a lock screen", note: "More than 40 themes", run: () => { Shell.setUp("lock"); } },
                    { icon: "stadia_controller", name: "Set up Windows", note: "Ararya Emulator builds a machine from an ISO file", run: () => Shell.emulator = true }]
                Rectangle {
                    id: way
                    required property var modelData
                    required property int index
                    width: parent.width; height: 82; radius: 24; color: Theme.card
                    Enter { of: way; order: way.index * 2; dx: 40; dy: 0 }
                    Rectangle { x: 18; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; radius: 16; color: Theme.selected; Icon { anchors.centerIn: parent; text: way.modelData.icon; size: 22; color: Theme.selectedText } }
                    Column { x: 82; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Label { text: way.modelData.name; bold: true; font.pixelSize: Theme.px(15) }
                        Label { text: way.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                    Icon { anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } text: "arrow_forward"; size: 20; color: Theme.variant }
                    StateLayer { onClicked: way.modelData.run() }
                }
            }
        }
    }
}
