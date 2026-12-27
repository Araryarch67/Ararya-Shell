import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings
import qs.modules.dialogs

// Ararya Game: games of every shop in one place, how each one runs, builds of Proton, GameMode and MangoHud (scripts/game.py)
AppWindow {
    id: win
    title: "Ararya Game"
    wide: 1080; tall: 720
    onQuit: Shell.game = false
    readonly property string script: Quickshell.shellPath("scripts/game.py")
    property var info: ({ found: true, games: [], new: [], tools: [], have: {} })
    property bool known: false
    property var staged: ({})            // appid: { tool, options }, not saved yet
    property string open: ""             // game shown large
    readonly property var game: info.games.find(g => g.id === open) ?? null
    property var shelf: []               // builds to download
    property var sizes: ({})
    property var perf: null
    property string trouble: ""
    property string news: ""
    property bool asking: false          // Steam has to close first
    readonly property int changes: Object.keys(staged).length
    property string shop: ""             // games of one shop only
    readonly property var shops: [...new Set(info.games.filter(g => !g.launcher).map(g => g.from))]
    readonly property var rows: info.games.filter(g => !g.launcher).filter(g => shop === "" || !shops.includes(shop) || g.from === shop)
    readonly property var fresh: info.new ?? []        // installed by an installer, not on the shelf yet
    function take(n) { run(r => { page = 0; shop = ""; news = `${n.name} is on your shelf`; if (open !== "") open = r.id; }, "take", n.of, n.name); }
    readonly property string playing: info.games.find(g => g.running)?.name ?? ""
    pages: [{ name: "Games", icon: "sports_esports", body: shelfPage }, { name: "Shops", icon: "storefront", body: shopsPage }, { name: "Proton", icon: "layers", title: "Proton builds", body: protonPage }, { name: "Performance", icon: "speed", body: perfPage }, { name: "Tools", icon: "handyman", title: "What games need", body: toolsPage }]
    mood: getter.running || saver.running ? "work" : trouble ? "worry" : news ? "happy" : "idle"
    says: trouble || (saver.running ? "Saving. Steam comes back by itself" : getter.running ? getter.words : asking ? "Steam forgets changes made while it is open. I close it, save, and open it again" : news ? news : changes ? "Not saved yet" : page === 0 && fresh.length && open === "" ? `${fresh[0].name} is installed. Shall I put it on the shelf?` : playing ? `${playing} is running. Have fun` : page === 0 ? "Pick a game to choose how it runs" : page === 1 ? "You sign in at the shop itself. I never see your password" : page === 2 ? "Builds from here already have the size and letters that fit your screen" : page === 3 ? "Changes count from the next start of a game" : "")
    onPageChanged: { trouble = ""; news = ""; if (page === 2) { if (!shelf.length) catalog.running = true; weigh.running = true; } if (page === 3) look2.running = true; }

    function reply(text, f) { try { const r = JSON.parse(text.trim().split("\n").pop()); if (r.error) win.trouble = r.error; else f(r); } catch (e) { win.trouble = "Stopped unexpectedly"; } }
    function cmd(...a) { return ["python3", "-I", script, ...a]; }
    Connections { target: Jobs; function onEnded(j) { look.running = true; look2.running = true; } }
    Process { id: look; running: true; command: win.cmd("state"); stdout: StdioCollector { onStreamFinished: win.reply(text, r => { win.known = true; if (JSON.stringify(r) !== JSON.stringify(win.info)) win.info = r; if (win.settling) win.settle(); }) } }
    // is there a newer DW-Proton? Asked once when it opens, and the answer is kept for an hour
    onKnownChanged: if (anime.length) catalog.running = true
    Timer { interval: 4000; repeat: true; running: true; onTriggered: if (!saver.running) look.running = true }
    Process { id: catalog; command: win.cmd("catalog"); stdout: StdioCollector { onStreamFinished: win.reply(text, r => win.shelf = r.sources) } }
    Process { id: weigh; command: win.cmd("tools"); stdout: StdioCollector { onStreamFinished: win.reply(text, r => { const m = {}; for (const t of r.tools) m[t.name] = t.size; win.sizes = m; }) } }
    Process { id: look2; command: win.cmd("perf"); stdout: StdioCollector { onStreamFinished: win.reply(text, r => win.perf = r) } }
    Process {
        id: saver
        stdout: StdioCollector { onStreamFinished: win.reply(text, r => { if (r.ask) { win.asking = true; return; } win.staged = {}; win.asking = false; if (win.then) { Qt.callLater(win.then); win.then = null; } win.news = r.restarted ? "Saved. Steam is on its way back" : "Saved"; look.running = true; }) }
    }
    Process {
        id: act
        property var done: null
        stdout: StdioCollector { onStreamFinished: win.reply(text, r => { if (r.gamemode) win.perf = r; if (act.done) act.done(r); look.running = true; }) }
    }
    function run(done, ...a) { if (act.running) return; trouble = ""; news = ""; act.done = done; act.command = cmd(...a); act.running = true; }
    function save() { if (saver.running) return; trouble = ""; news = ""; saver.command = cmd("save", JSON.stringify({ games: staged }), ...(asking ? ["restart"] : [])); saver.running = true; }
    Process {
        id: getter
        property string tag
        property real part: 0
        property real speed: 0
        property string step
        property var then: null       // what comes after it, instead of the usual words
        readonly property string words: step === "open" ? `Unpacking ${tag}` : `Fetching ${tag}`
        onExited: { then = null; look.running = true; }
        stdout: SplitParser {
            onRead: line => {
                let r; try { r = JSON.parse(line); } catch (e) { return; }
                if (r.step) { getter.step = r.step; if (r.part) { getter.part = r.part; getter.speed = r.speed; } }
                else if (r.error) win.trouble = r.error;
                else { const f = getter.then; getter.then = null; win.news = `${getter.tag} is ready`; catalog.running = true; weigh.running = true; if (f) Qt.callLater(f, r); }
            }
        }
    }
    function load(tag, then, ...a) { if (getter.running) return; trouble = ""; news = ""; getter.tag = tag; getter.then = then; getter.part = 0; getter.speed = 0; getter.step = "load"; getter.command = ["setpriv", "--pdeathsig", "TERM", ...cmd(...a)]; getter.running = true; }
    function fetch(row, then) { load(row.tag, row.source === "dw" ? () => { settling = true; look.running = true; if (then) then(); } : then ?? null, "get", row.source, row.tag); }

    // ---- anime games: always the newest DW-Proton. Ours take it at the start, those of Steam and Heroic have it saved
    readonly property string dw: info.dw ?? ""
    readonly property var dwRow: shelf.find(s => s.id === "dw")?.rows[0] ?? null
    readonly property var anime: info.games.filter(g => g.anime)
    readonly property var strays: dw ? anime.filter(g => !g.id.startsWith("own:") && g.tool !== dw) : []
    readonly property bool dwOld: !!dwRow && dw !== "" && !dwRow.have && later(dwRow.tag, dw)
    property alias getter: getter
    property alias saver: saver
    property bool settling: false        // a new one came, so move them over
    property var then: null              // a start that waits until it is saved
    function later(a, b) { const x = a.match(/\d+/g) ?? [], y = b.match(/\d+/g) ?? []; for (let i = 0; i < x.length; i++) if (+x[i] !== +(y[i] ?? 0)) return +x[i] > +(y[i] ?? 0); return false; }
    function settle() { settling = false; if (!strays.length) return; for (const g of strays) stage(g, "tool", dw); save(); }
    function needDw(then) { if (dwRow) fetch(dwRow, then); else { trouble = catalog.running ? "Looking for DW-Proton. Try again in a moment" : "No answer from the makers of DW-Proton. Check the internet connection"; catalog.running = true; } }
    function start(g) {
        if (g.anime && !dw) return needDw(() => start(g));
        if (strays.some(s => s.id === g.id)) { win.then = () => start(Object.assign({}, g, { anime: "" })); return settle(); }
        run(() => news = `${g.name} is starting`, "play", g.id);
    }
    // HoYoPlay: its installer comes from HoYoverse, and you agree to its terms in there
    function hoyoplay() {
        if (!dw) return needDw(() => hoyoplay());
        load("HoYoPlay", r => { run(() => { news = "Its installer opens. HoYoPlay shows up here when it is done"; }, "play", r.id); }, "hoyoplay");
    }
    function upgrade(l) { load(`HoYoPlay ${l.new}`, null, "update", l.id); }

    // ---- what is chosen, saved or not
    function toolOf(g) { return staged[g.id]?.tool ?? g.tool; }
    function optionsOf(g) { return staged[g.id]?.options ?? g.options; }
    function stage(g, key, v) {
        const all = Object.assign({}, staged), one = Object.assign({}, all[g.id]);
        if (g[key] === v) delete one[key]; else one[key] = v;
        if (Object.keys(one).length) all[g.id] = one; else delete all[g.id];
        staged = all; asking = false; news = ""; trouble = "";
    }
    function nice(name) { return name === "" ? "Steam decides" : info.tools.find(t => t.name === name)?.title.replace(/-x86_64$/, "") ?? name; }
    // launch options: words before %command% wrap the game, words after it go to the game
    function halves(o) { const i = o.indexOf("%command%"); return i < 0 ? ["", o.trim()] : [o.slice(0, i).trim(), o.slice(i + 9).trim()]; }
    function has(o, word) { return halves(o)[0].split(/\s+/).includes(word); }
    function flip(o, word, on) {
        let [pre, post] = halves(o);
        pre = pre.replace(new RegExp("(^|\\s+)" + word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "(?=\\s|$)", "g"), "").trim();
        if (on && word.includes("=")) pre = (word + " " + pre).trim();
        else if (on && word === "prime-run") { const lead = pre.match(/^(?:\w+=(?:"[^"]*"|'[^']*'|\S*)(?:\s+|$))*/)[0]; pre = (lead.trim() + " prime-run " + pre.slice(lead.length)).trim(); }
        else if (on) pre = (pre + " " + word).trim();
        return pre ? pre + " %command%" + (post ? " " + post : "") : post;
    }
    // the limit of one game, in its launch options. The words are those of scripts/parts/game/frames.py
    readonly property var capWords: [/^DXVK_CONFIG=("(\w+\.maxFrameRate=\d+;?)*"|)$/, /^DXVK_FRAME_RATE=\d+$/, /^VKD3D_FRAME_RATE=\d+$/]
    function capOf(o) { const w = halves(o)[0].split(/\s+/).find(w => capWords[2].test(w)); return w ? w.split("=")[1] : ""; }
    function cap(o, n) {
        let [pre, post] = halves(o);
        pre = pre.split(/\s+/).filter(w => w && !capWords.some(r => r.test(w))).join(" ");
        if (n !== "") pre = (`DXVK_CONFIG=${n === "0" ? "" : `"dxvk.maxFrameRate=${n};dxgi.maxFrameRate=${n};d3d9.maxFrameRate=${n}"`} DXVK_FRAME_RATE=${n} VKD3D_FRAME_RATE=${n} ` + pre).trim();
        return pre ? pre + " %command%" + (post ? " " + post : "") : post;
    }
    function hours(m) { return m < 1 ? "" : m < 60 ? `${m} min played` : `${(m / 60).toFixed(m < 600 ? 1 : 0)} h played`; }

    FileDialog { id: ask; title: "A Windows game or its installer"; nameFilters: ["Windows programs (*.exe *.msi *.bat)", "All files (*)"]; onAccepted: win.run(r => { win.page = 0; win.shop = ""; win.open = r.id; win.news = "Added. Press Play"; }, "add", String(selectedFile)) }
    FolderDialog { id: askDiscs; title: "The folder with your PlayStation games"; onAccepted: win.run(() => { win.news = "They are under Games now"; }, "folder", String(selectedFolder)) }
    heading: [
        Btn { visible: win.page === 0 && win.open === ""; icon: "add"; word: "Add a game"; onClicked: ask.open() },
        Btn { visible: win.page === 0 && win.open !== ""; icon: "arrow_back"; word: "All games"; onClicked: win.open = "" },
        Btn { visible: win.changes > 0; icon: "undo"; word: "Forget"; onClicked: { win.staged = {}; win.asking = false; win.then = null; } },
        Btn { visible: win.changes > 0 || saver.running; enabled: !saver.running; main: true; icon: saver.running ? "hourglass_top" : win.asking ? "restart_alt" : "save"; word: saver.running ? "Saving" : win.asking ? "Restart Steam and save" : "Save"; onClicked: win.save() }
    ]

    component Page: Flickable {
        id: flick
        default property alias rows: col.data
        contentHeight: col.height + 20; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: col; width: flick.width; spacing: 16 }
    }
    component Switch: SetRow {
        id: sw
        property bool on
        property bool can: true
        signal flipped()
        Toggle { anchors.verticalCenter: parent.verticalCenter; enabled: sw.can; on: sw.on; onToggled: sw.flipped() }
    }
    FileDialog { id: askCover; title: "A cover or an icon"; nameFilters: ["Pictures and programs (*.png *.jpg *.jpeg *.webp *.ico *.exe)"]; onAccepted: win.dress({ cover: win.local(selectedFile) }) }
    FileDialog { id: askExe; title: "The program of this game"; nameFilters: ["Windows programs (*.exe *.msi *.bat)", "All files (*)"]; onAccepted: win.run(() => win.news = "From now on Play starts this one", "set", win.open, JSON.stringify({ exe: win.local(selectedFile) })) }
    function local(url) { return decodeURIComponent(String(url)).replace("file://", ""); }
    function dress(what) { run(null, "set", open, JSON.stringify(what)); }
    // a question before something that cannot be taken back at once
    component Sure: Btn {
        id: sure
        property string ask
        property string plain
        property bool really: false
        signal agreed()
        word: really ? ask : plain; danger: really
        onClicked: if (really) { really = false; agreed(); } else { really = true; calm.restart(); }
        Timer { id: calm; interval: 4000; onTriggered: sure.really = false }
    }

    Component {
        id: shelfPage
        Item {
            Chips { id: sift; visible: !win.game && win.shops.length > 1; width: parent.width; value: win.shops.includes(win.shop) ? win.shop : ""; onPicked: v => win.shop = v; options: [{ name: "All", value: "" }, ...win.shops.map(s => ({ name: s, value: s }))] }
            Column {
                id: arrivals
                y: sift.visible ? 46 : 0; width: parent.width - 14; spacing: 8; visible: !win.game && (win.fresh.length > 0 || dwNote.wanted)
                DwNote { id: dwNote; app: win }
                Item {
                    visible: win.fresh.length > 1; width: parent.width; height: 34
                    Label { x: 6; anchors.verticalCenter: parent.verticalCenter; bold: true; color: Theme.accent; text: "Just installed" }
                    Btn { anchors.right: parent.right; icon: "playlist_add"; word: `Add all ${win.fresh.length}`; onClicked: win.run(() => win.news = "They are on your shelf", "take", win.fresh[0].of) }
                }
                Repeater { model: ScriptModel { values: win.fresh.slice(0, 3); objectProp: "name" } Fresh { required property var modelData; n: modelData; onAdded: win.take(n); onRefused: win.run(null, "skip", n.of, n.name) } }
            }
            GridView {
                id: grid
                anchors { fill: parent; topMargin: (sift.visible ? 46 : 0) + (arrivals.visible ? arrivals.height + 14 : 0) } visible: !win.game; clip: true; boundsBehavior: Flickable.StopAtBounds
                readonly property int across: Math.max(2, Math.floor(width / 196))
                cellWidth: width / across; cellHeight: cellWidth * 1.5 + 44
                model: ScriptModel { values: win.rows.map(g => g.id) }
                delegate: Item {
                    id: card
                    required property string modelData
                    readonly property var g: win.info.games.find(x => x.id === modelData) ?? ({ name: "", cover: "", options: "", tool: "", id: "" })
                    width: grid.cellWidth; height: grid.cellHeight
                    Poster {
                        id: art
                        width: parent.width - 14; height: width * 1.5; game: card.g
                        Rectangle {
                            visible: !!card.g.running; x: 10; y: 10; width: now.implicitWidth + 20; height: 24; radius: 12; color: Theme.accent
                            Label { id: now; anchors.centerIn: parent; text: "Running"; bold: true; color: Theme.accentText; font.pixelSize: Theme.px(11) }
                        }
                        StateLayer { radius: 22; onClicked: win.open = card.modelData }
                    }
                    Label { anchors { top: art.bottom; topMargin: 6 } x: 6; width: art.width - 12; elide: Text.ElideRight; text: card.g.name; bold: true }
                    Label { anchors { top: art.bottom; topMargin: 23 } x: 6; width: art.width - 12; elide: Text.ElideRight; text: card.g.missing ? "The program is gone" : card.g.from === "Lutris" ? "From Lutris" : card.g.emulator ? card.g.from : card.g.from === "Steam" || card.g.tool || win.toolOf(card.g) ? win.nice(win.toolOf(card.g)) : "From " + card.g.from; color: win.staged[card.modelData] ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(11) }
                }
            }
            Column {
                anchors.centerIn: parent; spacing: 12; visible: win.known && win.rows.length === 0 && !win.game
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "sports_esports"; size: 54; color: Theme.dim }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.info.found ? "Your games show up here, from every shop you use" : "Open Steam and sign in once, then your games show up here"; color: Theme.dim }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; main: true; icon: win.info.found ? "storefront" : "handyman"; word: win.info.found ? "Choose a shop" : "What games need"; onClicked: win.page = win.info.found ? 1 : 4 }
            }
            Loader { anchors.fill: parent; active: !!win.game; sourceComponent: onePage }
        }
    }
    Component {
        id: onePage
        Page {
            id: one
            readonly property var g: win.game ?? ({ id: "", name: "", options: "", tool: "", hero: "", look: false, prefix: "", minutes: 0, size: 0, advice: "" })
            property bool renaming: false
            function rename(t) { renaming = false; t = t.trim(); if (t !== g.name && (t || g.given)) win.dress({ name: t === g.given ? "" : t }); }
            readonly property string opts: win.optionsOf(g)
            readonly property var near: win.fresh.filter(n => own && n.prefix === g.prefix)
            readonly property bool steam: /^\d+$/.test(g.id)
            readonly property bool own: g.id.startsWith("own:")
            readonly property bool lutris: g.id.startsWith("lutris:")
            readonly property bool ps: g.id.startsWith("ps:")
            readonly property string tool: win.toolOf(g)
            ClippingRectangle {
                width: parent.width; height: 210; radius: 28; color: Theme.selected
                Image { anchors.fill: parent; source: one.g.hero ? Files.url(one.g.hero) : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1600 }
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0.3; color: "transparent" } GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.92) } } }
                Poster {
                    id: face
                    x: 20; anchors.verticalCenter: parent.verticalCenter; width: 112; height: 168; radius: 18; game: one.g; named: false
                    Icon { anchors.centerIn: parent; visible: !one.g.cover; text: "add_photo_alternate"; size: 34; color: Theme.dim }
                    Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: 8 } width: 30; height: 30; radius: 15; color: Theme.accent; Icon { anchors.centerIn: parent; text: "edit"; size: 16; color: Theme.accentText } }
                    StateLayer { radius: 18; onClicked: askCover.open() }
                }
                Column {
                    x: 152; anchors { bottom: parent.bottom; bottomMargin: 22 } spacing: 4; width: parent.width - x - 160
                    Row {
                        width: parent.width; spacing: 10; visible: !one.renaming
                        Label { width: Math.min(implicitWidth, parent.width - 44); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: one.g.name; bold: true; font.pixelSize: Theme.px(26) }
                        Rectangle { width: 34; height: 34; radius: 17; anchors.verticalCenter: parent.verticalCenter; color: Qt.alpha(Theme.base, 0.7); Icon { anchors.centerIn: parent; text: "edit"; size: 18; color: Theme.text } StateLayer { onClicked: { one.renaming = true; naming.text = one.g.name; naming.take(); } } }
                    }
                    Row {
                        width: parent.width; spacing: 8; visible: one.renaming
                        Field {
                            id: naming
                            width: Math.min(380, parent.width - 90); implicitHeight: 40; radius: 20; color: Theme.base; value: one.g.name; hint: one.g.given ?? "Name"
                            onSent: one.rename(text)
                        }
                        Btn { anchors.verticalCenter: parent.verticalCenter; main: true; icon: "check"; word: ""; onClicked: one.rename(naming.text) }
                        Btn { anchors.verticalCenter: parent.verticalCenter; icon: "close"; word: ""; onClicked: one.renaming = false }
                    }
                    Label { text: [one.g.from, win.hours(one.g.minutes), one.g.size ? Files.size(one.g.size) : ""].filter(x => x).join("  \u00b7  "); color: Theme.variant }
                }
                Btn {
                    anchors { right: parent.right; rightMargin: 22; bottom: parent.bottom; bottomMargin: 20 }
                    implicitHeight: 44; radius: 22; main: true; enabled: (!one.g.running || !!one.g.launcher) && !win.staged[one.g.id]; opacity: enabled ? 1 : 0.5
                    icon: one.g.running ? "stadia_controller" : "play_arrow"; word: one.g.running && one.g.launcher ? "Show" : one.g.running ? "Running" : win.staged[one.g.id] ? "Save first" : "Play"
                    onClicked: win.start(one.g)
                }
                Sure {
                    visible: !!one.g.running; anchors { right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    icon: "cancel"; plain: "It hangs"; ask: "Close it, unsaved is lost"; onAgreed: win.run(() => win.news = `${one.g.name} is closed`, "stop", one.g.id)
                }
            }
            Column {
                width: parent.width; spacing: 8; visible: one.near.length > 0
                Repeater { model: ScriptModel { values: one.near; objectProp: "name" } Fresh { required property var modelData; n: modelData; onAdded: win.take(n); onRefused: win.run(null, "skip", n.of, n.name) } }
            }
            Group {
                visible: one.lutris
                title: "Runs with"
                SetRow { title: "Lutris decides"; note: "Its own settings choose Wine or Proton. Builds from the Proton page show up there too"; Btn { icon: "open_in_new"; word: "Open Lutris"; onClicked: Quickshell.execDetached(["lutris"]) } }
            }
            Group {
                visible: one.ps
                title: "Runs with"
                SetRow {
                    title: one.g.emulator ?? ""; note: one.g.ready ? "Controllers and graphics are set in there" : "Not installed yet"
                    Btn { icon: one.g.ready ? "open_in_new" : "storefront"; word: one.g.ready ? "Open " + one.g.emulator : "Go to Shops"; onClicked: { const c = win.info.consoles.find(c => c.emulator === one.g.emulator); if (one.g.ready && c) Quickshell.execDetached([c.open]); else win.page = 1; } }
                }
                SetRow { title: "Files"; note: one.g.folder; Btn { icon: "folder_open"; word: "Open"; onClicked: Quickshell.execDetached(["gio", "open", one.g.folder]) } }
            }
            Group {
                visible: !!one.g.anime
                title: "Runs with"
                SetRow {
                    title: "The newest DW-Proton"; note: win.dw ? `Now ${win.nice(win.dw)}. Anime games always run with it` : "Anime games always run with it. It is fetched before the first start"
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: win.dw && !win.dwOld ? "check_circle" : "download"; size: 24; color: Theme.accent }
                }
                Switch { visible: one.g.anime === "marked"; title: "Anime game"; note: "Turn it off to choose another Proton"; on: true; onFlipped: win.run(null, "anime", one.g.id, "off") }
            }
            DwNote { app: win }
            Group {
                visible: !one.lutris && !one.ps && !one.g.anime
                title: "Runs with"
                Item {
                    width: parent.width; height: builds.height + 28
                    Chips { id: builds; x: 18; y: 14; width: parent.width - 36; value: one.tool; onPicked: v => win.stage(one.g, "tool", v); options: [{ name: one.steam ? "Steam decides" : one.own ? "Newest of umu" : "Heroic decides", value: "" }, ...win.info.tools.map(t => ({ name: win.nice(t.name), value: t.name }))] }
                }
                Switch { title: "Anime game"; note: "Then it always runs with the newest DW-Proton"; on: false; onFlipped: { win.settling = true; win.run(null, "anime", one.g.id, "on"); } }
            }
            Group {
                title: "While it runs"
                Switch {
                    readonly property bool all: win.info.boost !== false
                    title: "GameMode"; can: !!win.info.have?.gamemode && all; on: can && one.g.boost !== false
                    note: !win.info.have?.gamemode ? "Not installed, see Tools" : !all ? "Off for every game, see Performance" : "On by itself when you play from here: the processor at full speed, and the screen stays on"
                    onFlipped: { if (on && win.has(one.opts, "gamemoderun")) win.stage(one.g, "options", win.flip(one.opts, "gamemoderun", false)); win.run(null, "boost", one.g.id, on ? "off" : "on"); }
                }
                Switch { visible: one.steam || one.own; title: "MangoHud"; can: !!win.info.have?.mangohud; note: can ? "Frames per second and temperatures over the game" : "Not installed, see Tools"; on: win.has(one.opts, "mangohud"); onFlipped: win.stage(one.g, "options", win.flip(one.opts, "mangohud", !on)) }
                SetRow {
                    visible: one.steam || one.own; title: "Frame limit"; note: "Of its own, or the one under Performance"
                    Chips { anchors.verticalCenter: parent.verticalCenter; width: 400; value: win.capOf(one.opts); onPicked: v => win.stage(one.g, "options", win.cap(one.opts, v)); options: [{ name: "As everywhere", value: "" }, { name: "None", value: "0" }, ...["30", "60", "120"].map(n => ({ name: n, value: n }))] }
                }
                Switch { visible: (one.steam || one.own) && !!win.info.have?.nvidia; title: "NVIDIA card"; note: "Most games find the fast card by themselves. Turn this on for one that does not"; on: win.has(one.opts, "prime-run"); onFlipped: win.stage(one.g, "options", win.flip(one.opts, "prime-run", !on)) }
                Switch { visible: one.steam || one.own; title: "Straight to Wayland"; note: "Without XWayland in between. New, and some games do not start with it"; on: win.has(one.opts, "PROTON_ENABLE_WAYLAND=1"); onFlipped: win.stage(one.g, "options", win.flip(one.opts, "PROTON_ENABLE_WAYLAND=1", !on)) }
                Item {
                    visible: one.steam || one.own
                    width: parent.width; height: 62
                    Field { id: raw; x: 18; y: 10; width: parent.width - 36; implicitHeight: 40; radius: 20; value: one.opts; hint: "Launch options of your own, such as %command% -dx11"; onAccepted: t => win.stage(one.g, "options", t.trim()) }
                }
            }
            Group {
                visible: !!one.g.mine || !!one.g.given
                title: "Name and picture"
                SetRow { title: "Changed by you"; note: one.g.given ? `The shop calls it ${one.g.given}` : "The picture is one of yours"
                    Btn { visible: !!one.g.given; anchors.verticalCenter: parent.verticalCenter; icon: "undo"; word: "Its own name"; onClicked: win.dress({ name: "" }) }
                    Btn { visible: !!one.g.mine; anchors.verticalCenter: parent.verticalCenter; icon: "hide_image"; word: "Its own picture"; onClicked: win.dress({ cover: "" }) } }
            }
            Group {
                visible: !one.lutris && !one.ps
                title: "Its Windows"
                Switch {
                    title: `Size and letters that fit this screen`; can: (one.own || one.g.prefix !== "") && !one.g.running && !act.running
                    note: one.g.prefix === "" && !one.own ? "Made at the first start. A Proton build from here has this on already" : one.g.running ? "Close the game to change this" : `Drawn at ${Math.round((win.info.scale ?? 1) * 100)}%, so launchers and menus are not tiny. Turn it off for an old game that gets blurry`
                    on: !!one.g.look; onFlipped: win.run(null, "look", one.g.id, on ? "off" : "on")
                }
                SetRow {
                    visible: one.own
                    title: one.g.missing ? "The program is gone" : one.g.installer ? "This is an installer" : "Program"; note: one.g.installer && !one.g.missing ? "Play it once. What it installs shows up here, or choose the game yourself" : (one.g.exe ?? "").replace(Quickshell.env("HOME"), "~")
                    Btn { anchors.verticalCenter: parent.verticalCenter; main: !!one.g.missing || !!one.g.installer; icon: "file_open"; word: "Choose the game"; onClicked: { askExe.currentFolder = one.g.prefix ? one.g.prefix + "/drive_c" : one.g.folder; askExe.open(); } }
                }
                SetRow {
                    visible: one.g.folder !== "" || one.g.prefix !== ""
                    title: "Files"; note: "Where the game is, and its drive C with saves and settings"
                    Btn { icon: "folder_open"; word: "Game"; onClicked: Quickshell.execDetached(["gio", "open", one.g.folder]) }
                    Btn { visible: one.g.prefix !== ""; icon: "hard_drive"; word: "Drive C"; onClicked: Quickshell.execDetached(["gio", "open", one.g.prefix + "/drive_c"]) }
                }
                SetRow { visible: one.own; title: "Remove it from here"; note: one.g.prefix ? "Remove takes it off this list. With its Windows, the saves in there go to the trash too" : "The game stays on the disk"
                    Sure { visible: one.g.prefix !== ""; icon: "delete"; plain: "With its Windows"; ask: "Yes, saves too"; onAgreed: win.run(() => { win.open = ""; win.news = "Removed. Its Windows is in the trash"; }, "forget", one.g.id, "all") }
                    Sure { icon: "playlist_remove"; plain: "Remove"; ask: "Yes, remove"; onAgreed: win.run(() => { win.open = ""; win.news = "Removed from the list"; }, "forget", one.g.id) } }
            }
        }
    }
    component Shop: SetRow {
        id: shopRow
        property bool have
        property var get: []            // [helper for the AUR or nothing, package]
        property var go: []
        property int games: 0
        property string word: "Open"
        property string start: ""      // a launcher on the shelf
        property var fetch: null       // a way of its own to install it
        property string sign: ""
        pic: sign
        Label { visible: shopRow.games > 0; anchors.verticalCenter: parent.verticalCenter; text: shopRow.games === 1 ? "1 game" : `${shopRow.games} games`; color: Theme.dim }
        Btn { anchors.verticalCenter: parent.verticalCenter; visible: shopRow.have || shopRow.get.length > 0 || !!shopRow.fetch; enabled: shopRow.have || !shopRow.fetch || !getter.running; main: !shopRow.have; icon: shopRow.have ? "open_in_new" : "download"; word: shopRow.have ? shopRow.word : "Install"; onClicked: if (shopRow.start) win.start(win.info.games.find(g => g.id === shopRow.start) ?? { id: shopRow.start, name: shopRow.title, anime: "" }); else if (!shopRow.have && shopRow.fetch) shopRow.fetch(); else if (shopRow.have) Quickshell.execDetached(shopRow.go); else if (shopRow.get[0]) Jobs.aur(shopRow.title, shopRow.get[0], shopRow.get[1]); else Jobs.install(shopRow.title, [shopRow.get[1]]) }
    }
    Component {
        id: shopsPage
        Page {
            readonly property var have: win.info.have ?? ({})
            readonly property string aur: have.aur ?? ""
            function many(...names) { return win.info.games.filter(g => !g.launcher && names.includes(g.from)).length; }
            id: mall
            Group {
                title: "Shops"
                Shop { title: "Steam"; note: "Sign in there. What you install shows up here"; have: !!mall.have.steam; get: ["", "steam"]; go: ["steam"]; games: mall.many("Steam") }
                Shop { title: "Epic Games, GOG and Amazon"; note: have ? "Through Heroic. Sign in there, and what you install shows up here" : mall.aur ? "Through Heroic, which comes from the AUR. You see what is installed before it starts" : "Through Heroic. It is in the AUR, so you need yay or paru first"; have: !!mall.have.heroic; get: mall.aur ? [mall.aur, "heroic-games-launcher-bin"] : []; go: ["heroic"]; games: mall.many("Epic", "GOG", "Amazon", "Heroic") }
                Shop { title: "Battle.net, EA, Ubisoft, Humble and more"; note: "Through Lutris, which has an installer for each"; have: !!mall.have.lutris; get: ["", "lutris"]; go: ["lutris"]; games: mall.many("Lutris") }
                Shop { visible: !(win.info.launchers ?? []).some(l => l.name === "HoYoPlay"); title: "HoYoPlay"; note: mall.have.umu ? "Genshin Impact, Honkai: Star Rail, Zenless Zone Zero. From HoYoverse itself, about 200 MB" + (win.dw ? "" : ", and DW-Proton to run it") : "Needs umu-launcher first, see Tools"; have: false; fetch: mall.have.umu ? win.hoyoplay : null; HowFar { of: getter; mine: getter.command.includes("hoyoplay") } }
                Repeater {
                    model: win.info.launchers ?? []
                    Shop {
                        id: house
                        required property var modelData
                        readonly property bool mine: getter.running && getter.command.includes("update")
                        title: modelData.name; sign: modelData.icon ?? ""; have: true
                        note: [mine ? getter.words : modelData.new ? `Version ${modelData.new} is out, you have ${modelData.version}` : modelData.version ? `Version ${modelData.version}` : "", mine || modelData.new ? "" : "What you install in there shows up under Games"].filter(x => x).join("  \u00b7  ")
                        HowFar { of: getter; mine: house.mine }
                        Btn { visible: !!house.modelData.new && !house.mine; enabled: !getter.running; anchors.verticalCenter: parent.verticalCenter; main: true; icon: "upgrade"; word: "Update"; onClicked: win.upgrade(house.modelData) }
                         games: mall.many(modelData.name); start: modelData.id; Btn { anchors.verticalCenter: parent.verticalCenter; icon: "tune"; word: ""; onClicked: { win.open = house.modelData.id; win.page = 0; } }
                    }
                }
            }
            Group {
                title: "PlayStation"
                SetRow {
                    title: "Your PlayStation games"; note: "Choose a folder with your own discs, such as ISO, CHD, CUE or PBP. I find out which console each is for"
                    Btn { anchors.verticalCenter: parent.verticalCenter; main: true; icon: "create_new_folder"; word: "Add a folder"; onClicked: askDiscs.open() }
                }
                Repeater {
                    model: win.info.folders ?? []
                    SetRow { id: place; required property string modelData; title: modelData.split("/").pop(); note: modelData; Btn { anchors.verticalCenter: parent.verticalCenter; icon: "playlist_remove"; word: "Take off"; onClicked: win.run(null, "unfolder", place.modelData) } }
                }
                Repeater {
                    model: win.info.consoles ?? []
                    Shop {
                        id: console_
                        required property var modelData
                        title: modelData.name
                        note: [modelData.emulator, !have && !modelData.repo && !mall.aur ? "in the AUR, so you need yay or paru first" : !have && !modelData.repo ? "from the AUR" : "", !have || modelData.set ? "" : modelData.firmware ? "needs the firmware that Sony offers, under File in there" : "needs the BIOS of your own console"].filter(x => x).join("  \u00b7  ")
                        have: modelData.open !== ""; go: [modelData.open]; games: mall.many(modelData.name)
                        get: modelData.repo ? ["", modelData.repo] : mall.aur ? [mall.aur, modelData.aur] : []
                        Btn { anchors.verticalCenter: parent.verticalCenter; visible: console_.have && console_.modelData.bios !== "" && !console_.modelData.set; icon: "folder_open"; word: "BIOS folder"; onClicked: Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && gio open "$1"', "sh", console_.modelData.bios]) }
                    }
                }
            }
            Group {
                title: "Without a shop"
                SetRow { title: "Your own Windows game"; note: mall.have.umu ? "Choose its .exe, or an installer. It gets a Windows folder of its own" : "Needs umu-launcher, see Tools"; Btn { anchors.verticalCenter: parent.verticalCenter; enabled: !!mall.have.umu; main: true; icon: "add"; word: "Add a game"; onClicked: ask.open() } }
            }
        }
    }
    Component {
        id: protonPage
        Page {
            Group {
                title: "Installed"
                Repeater {
                    model: ScriptModel { values: win.info.tools; objectProp: "name" }
                    SetRow {
                        id: tool
                        required property var modelData
                        readonly property var users: win.info.games.filter(g => win.toolOf(g) === modelData.name).map(g => g.name)
                        title: win.nice(modelData.name)
                        note: [modelData.own ? (win.sizes[modelData.name] ? Files.size(win.sizes[modelData.name]) : "") : "From Steam", users.length ? "Used by " + users.join(", ") : win.info.default === modelData.name ? "Used by every other game" : "Not used"].filter(x => x).join("  \u00b7  ")
                        Sure { visible: tool.modelData.own && !tool.users.length; anchors.verticalCenter: parent.verticalCenter; icon: "delete"; plain: "Delete"; ask: "Yes, move to trash"; onAgreed: win.run(() => { win.news = `${tool.title} is in the trash`; catalog.running = true; }, "drop", tool.modelData.name) }
                    }
                }
                SetRow { visible: win.info.tools.length === 0; title: "None yet"; note: "Steam fetches its own Proton with the first Windows game" }
            }
            Repeater {
                model: ScriptModel { values: win.shelf; objectProp: "id" }
                Group {
                    id: src
                    required property var modelData
                    property bool more: false
                    title: modelData.name
                    SetRow { title: src.modelData.note; note: src.modelData.rows.length ? "" : src.modelData.why || "Nothing here now"; Btn { visible: src.modelData.rows.length > 1; anchors.verticalCenter: parent.verticalCenter; icon: src.more ? "expand_less" : "expand_more"; word: src.more ? "Newest only" : "Older ones"; onClicked: src.more = !src.more } }
                    Repeater {
                        model: src.more ? src.modelData.rows : src.modelData.rows.slice(0, 1)
                        SetRow {
                            id: rel
                            required property var modelData
                            required property int index
                            readonly property bool mine: getter.running && getter.tag === modelData.tag
                            title: modelData.tag
                            note: mine ? (getter.step === "open" ? "Unpacking" : `${Math.round(getter.part * 100)}%` + (getter.speed ? `  \u00b7  ${Files.size(getter.speed)}/s  \u00b7  ${Math.max(1, Math.ceil(modelData.size * (1 - getter.part) / getter.speed / 60))} min left` : "")) : [index === 0 ? "Newest" : "", Files.when(Date.parse(modelData.date) / 1000), Files.size(modelData.size)].filter(x => x).join("  \u00b7  ")
                            Rectangle {
                                visible: rel.mine; anchors.verticalCenter: parent.verticalCenter; width: 180; height: 8; radius: 4; color: Theme.line
                                Rectangle { height: 8; radius: 4; color: Theme.accent; width: Math.max(8, parent.width * (getter.step === "open" ? 1 : getter.part)); Behavior on width { Anim { type: Anim.Effects } } }
                            }
                            Btn {
                                anchors.verticalCenter: parent.verticalCenter
                                enabled: rel.mine || !getter.running && !rel.modelData.have; opacity: enabled || rel.modelData.have ? 1 : 0.5
                                main: !rel.modelData.have && !rel.mine; icon: rel.mine ? "close" : rel.modelData.have ? "check" : "download"; word: rel.mine ? "Stop" : rel.modelData.have ? "Installed" : "Install"
                                onClicked: if (rel.mine) getter.running = false; else win.fetch(rel.modelData)
                            }
                        }
                    }
                }
            }
            Row {
                spacing: 12
                Btn { visible: !catalog.running; icon: "refresh"; word: "Look for newer ones"; onClicked: { win.trouble = ""; catalog.command = win.cmd("catalog", "fresh"); catalog.running = true; } }
                Label { visible: catalog.running; text: "Looking for builds"; color: Theme.dim }
            }
        }
    }
    Component {
        id: perfPage
        Page {
            id: tune
            readonly property var gm: win.perf?.gamemode ?? ({})
            readonly property var hud: win.perf?.hud ?? ({})
            function mode(k, v) { win.run(null, "gamemode", JSON.stringify({ [k]: v })); }
            function show(k, v) { win.run(null, "mangohud", JSON.stringify({ [k]: v })); }
            Group {
                title: "GameMode"
                SetRow {
                    title: !win.perf ? "Looking" : !tune.gm.have ? "Not installed" : tune.gm.active ? "On right now" : "Ready"
                    note: !tune.gm.have ? "See Tools" : tune.gm.active ? "A game is using it" : win.info.boost !== false ? "Starts with every game you play from here" : "Switched off"
                    Icon { visible: !!tune.gm.have; anchors.verticalCenter: parent.verticalCenter; text: tune.gm.active ? "bolt" : "check_circle"; size: 24; color: Theme.accent }
                }
                SetRow { visible: !!tune.gm.have && !tune.gm.member; title: "Your account may not speed things up yet"; note: "Adds you to the group gamemode. It counts after you log in again"; Btn { anchors.verticalCenter: parent.verticalCenter; main: true; icon: "group_add"; word: "Fix"; onClicked: Jobs.run("GameMode", ["sh", "-c", "sudo usermod -aG gamemode \"$(id -un)\" && echo Done. Log in again."], { only: ["usermod"] }) } }
                Switch { visible: !!tune.gm.have; title: "For every game"; note: "Starts by itself with each game you play from here. One game can be left out on its own page"; on: win.info.boost !== false; onFlipped: win.run(null, "boost", "all", on ? "off" : "on") }
                Switch { visible: !!tune.gm.have; title: "Processor at full speed"; note: "More frames, more heat and a shorter battery"; on: !!tune.gm.speed; onFlipped: tune.mode("speed", !on) }
                Switch { visible: !!tune.gm.have; title: "Games go first"; note: "Other programs wait when the processor is full"; on: !!tune.gm.first; onFlipped: tune.mode("first", !on) }
                Switch { visible: !!tune.gm.have; title: "Keep the screen on"; note: "Also when you only use a controller"; on: !!tune.gm.awake; onFlipped: tune.mode("awake", !on) }
            }
            Group {
                title: "Frame limit"
                SetRow {
                    readonly property var fr: win.perf?.frames ?? ({ chosen: "screen", screen: 0 })
                    title: "For every game"; note: "More than the screen can show is only heat and noise. For games that run through Proton"
                    Chips { anchors.verticalCenter: parent.verticalCenter; width: 440; value: parent.parent.fr.chosen; onPicked: v => win.run(() => look2.running = true, "frames", v); options: [{ name: parent.parent.fr.screen ? `Like the screen, ${parent.parent.fr.screen}` : "Like the screen", value: "screen" }, { name: "None", value: "none" }, ...["60", "90", "120", "144"].map(n => ({ name: n, value: n }))] }
                }
            }
            Group {
                title: "MangoHud"
                SetRow {
                    title: tune.hud.have ? "What it shows" : "Not installed"; note: tune.hud.have ? "Shift right + F12 hides it and brings it back" : "See Tools"
                    Btn { visible: !!tune.hud.have && !!tune.hud.try; anchors.verticalCenter: parent.verticalCenter; icon: "visibility"; word: "Try it"; onClicked: Quickshell.execDetached(["mangohud", "vkcube"]) }
                }
                Item {
                    visible: !!tune.hud.have; width: parent.width; height: marks.height + 24
                    Flow {
                        id: marks; x: 18; y: 8; width: parent.width - 36; spacing: 8
                        Repeater {
                            model: [["fps", "FPS"], ["frametime", "Frame time"], ["frame_timing", "Graph"], ["gpu_stats", "Graphics card"], ["gpu_temp", "Card temperature"], ["gpu_power", "Card power"], ["vram", "Card memory"], ["cpu_stats", "Processor"], ["cpu_temp", "Processor temperature"], ["ram", "Memory"], ["battery", "Battery"], ["time", "Clock"], ["gamemode", "GameMode"], ["resolution", "Resolution"], ["horizontal", "One line"], ["hud_compact", "Compact"]]
                            Rectangle {
                                id: mark
                                required property var modelData
                                readonly property bool on: !!tune.hud[modelData[0]]
                                width: mw.implicitWidth + 26; height: 32; radius: on ? 16 : 10; color: on ? Theme.accent : Theme.surface
                                Behavior on color { CAnim {} }
                                Behavior on radius { Anim { type: Anim.FastSpatial } }
                                Label { id: mw; anchors.centerIn: parent; text: mark.modelData[1]; bold: mark.on; color: mark.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(12) }
                                StateLayer { tint: mark.on ? Theme.accentText : Theme.text; onClicked: tune.show(mark.modelData[0], !mark.on) }
                            }
                        }
                    }
                }
                SetRow { visible: !!tune.hud.have; title: "Place"; Chips { anchors.verticalCenter: parent.verticalCenter; width: 420; value: tune.hud.position; onPicked: v => tune.show("position", v); options: [{ name: "Top left", value: "top-left" }, { name: "Top", value: "top-center" }, { name: "Top right", value: "top-right" }, { name: "Bottom left", value: "bottom-left" }, { name: "Bottom right", value: "bottom-right" }] } }
                SetRow { visible: !!tune.hud.have; title: "Size"; Chips { anchors.verticalCenter: parent.verticalCenter; width: 300; value: tune.hud.font_size; onPicked: v => tune.show("font_size", v); options: [{ name: "Small", value: "18" }, { name: "Normal", value: "24" }, { name: "Large", value: "32" }, { name: "Huge", value: "44" }] } }
                SetRow { visible: !!tune.hud.have; title: "Its own frame limit"; note: "Also for games without Proton, when MangoHud is on"; Chips { anchors.verticalCenter: parent.verticalCenter; width: 380; value: tune.hud.fps_limit; onPicked: v => tune.show("fps_limit", v); options: [{ name: "None", value: "0" }, ...[30, 60, 90, 120, 144, 165].map(n => ({ name: String(n), value: String(n) }))] } }
            }
        }
    }
    Component { id: toolsPage; Page { PageGaming { width: parent.width; inside: true } } }
}
