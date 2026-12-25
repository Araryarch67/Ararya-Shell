import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.auth
import qs.modules.settings

// Ararya Assistant: Gemini, or a coding agent you have, reads the logs and says what is wrong. scripts/assist.py does the talking and decides what may be read
FloatingWindow {
    id: win
    title: "Ararya Assistant"
    color: Theme.base
    property size fit: Shell.room(1120, 780)
    Component.onCompleted: fit = fit
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit
    onClosed: Shell.assist = false
    readonly property string script: Quickshell.shellPath("scripts/assist.py")

    property bool ready: false
    property bool key: false
    property string model
    property var models: []
    property string engine: "gemini"
    property string to: "Google"           // who gets what is sent
    property var engines: []
    readonly property bool google: engine === "gemini"
    readonly property var others: engines.filter(e => e.id !== "gemini")
    readonly property var now: engines.find(e => e.id === engine) ?? ({ accounts: [] })
    readonly property var account: now.accounts.find(a => a.on) ?? ({ name: "Main" })
    property var chats: []                 // earlier conversations
    property string chat
    property string page: "chat"           // or accounts
    property bool aside: false             // the list over the page, in a narrow window
    readonly property bool wide: width >= 900
    function settle() { main.forceActiveFocus(); }     // the keys go to the window again, not to a field that just closed
    onPageChanged: { if (page === "accounts") { tell({ check: true }); win.settle(); } else input.forceActiveFocus(); }
    function left(t) { const s = t - Date.now() / 1000; if (!t) return ""; if (s <= 0) return "resets now"; if (s < 3600) return `resets in ${Math.ceil(s / 60)} min`; if (s < 86400) return `resets in ${Math.floor(s / 3600)} h ${Math.floor(s % 3600 / 60)} min`; return "resets " + Qt.formatDateTime(new Date(t * 1000), "ddd d MMM, HH:mm"); }
    function ago(t) { const d = new Date(t * 1000), n = new Date(), days = Math.round((new Date(n.getFullYear(), n.getMonth(), n.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000); return days <= 0 ? "Today" : days === 1 ? "Yesterday" : days < 7 ? "This week" : Qt.formatDate(d, "MMMM yyyy"); }
    function thousand(n) { return n < 1000 ? n : n < 1e6 ? (n / 1000).toFixed(n < 10000 ? 1 : 0) + "k" : (n / 1e6).toFixed(1) + "M"; }
    function took(m) { return [m.by + (m.account ? ", " + m.account : ""), m.model, m.in + m.out ? `${thousand(m.in)} tokens read, ${thousand(m.out)} written` : "", m.seconds + " s"].filter(x => x).join("  ·  "); }
    readonly property string engineName: engines.find(e => e.id === engine)?.name ?? "Gemini"
    function use(e) { if (busy) return; if (!e.have) { Qt.openUrlExternally(e.site); return; } setup = false; tell({ engine: e.id }); if (e.id !== "gemini") choosing = false; }
    function take(e, a) { if (busy) return; setup = false; tell({ account: [e.id, a.id] }); }
    property bool busy: false
    property string doing                  // what is being read right now
    property string refused
    property bool checking: false
    property bool setup: false             // the key
    property bool choosing: false          // the model
    readonly property bool connect: ready && (!key || setup)
    readonly property string modelName: google ? models.find(m => m.id === model)?.name ?? (model || "Gemini") : engineName + (model ? ", " + (models.find(m => m.id === model)?.name ?? model) : "")
    property string fixing
    property var states: ({})              // what became of the buttons
    function mark(id, s) { const o = Object.assign({}, states); o[id] = s; states = o; }

    function tell(o) { brain.write(JSON.stringify(o) + "\n"); }
    function ask(q) { q = q.trim(); if (!q || busy || !ready) return; if (!key) { setup = true; return; } busy = true; doing = "Thinking"; tell({ ask: q }); }
    function row(e) { return { kind: e.me !== undefined ? "me" : e.text !== undefined ? "text" : e.step !== undefined ? "step" : e.note ? "note" : e.card ? e.card.kind : "error", body: e.me ?? e.text ?? e.step ?? (e.note ? took(e.note) : undefined) ?? e.card?.title ?? e.error ?? "", more: e.sent ?? (e.card ? JSON.stringify(e.card) : e.act ?? "") }; }
    function add(e) { log.append(row(e)); list.follow(); }
    property string fresh                  // text that arrived since the last drawing
    function flush() {
        if (!fresh) return;
        const t = fresh; fresh = "";
        if (log.count && log.get(log.count - 1).kind === "text") log.setProperty(log.count - 1, "body", log.get(log.count - 1).body + t); else log.append(row({ text: t }));
        list.follow();
    }
    Timer { id: pace; interval: 70; onTriggered: win.flush() }
    ListModel { id: log }
    function waiting() {                   // a question asked from another place
        const q = Shell.assistAsk; if (!q || !ready) return;
        Shell.assistAsk = "";
        if (key && !busy) ask(q); else { input.text = q; }
    }
    Connections { target: Shell; function onAssistAskChanged() { win.waiting(); } }
    Process {
        id: brain
        running: true
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script]
        onExited: { win.busy = false; if (win.ready) win.add({ error: "The assistant stopped. Close this window and open it again.", act: "" }); }
        stdout: SplitParser { onRead: l => {
            let m; try { m = JSON.parse(l); } catch (e) { return; }
            if (m.text !== undefined) { win.fresh += m.text; win.doing = ""; if (!pace.running) pace.start(); return; }
            win.flush();
            if (m.view) { log.clear(); for (const e of m.view) if (e.text !== "") log.append(win.row(e)); list.positionViewAtEnd(); }
            else if (m.state) { win.key = m.state.key; win.model = m.state.model; win.models = m.state.models; win.engine = m.state.engine; win.to = m.state.to; win.engines = m.state.engines; if (!win.ready) { win.ready = true; } win.checking = false; Qt.callLater(win.waiting); }
            else if (m.chats) { win.chats = m.chats; win.chat = m.chat; }
            else if (m.doing !== undefined) win.doing = m.doing;
            else if (m.done) { win.busy = false; win.doing = ""; }
            else if (m.open) Quickshell.execDetached(DefaultApps.terminal(m.open));
            else if (m.saved) { win.setup = false; win.refused = ""; secret.text = ""; }
            else if (m.refused) win.refused = m.refused;
            else if (m.ran) { win.mark(m.ran, m.code === 0 ? "ran" : "failed"); if (m.acted && !win.busy) win.tell({ acted: m.acted, ok: m.code === 0, said: m.said }); }
            else { win.add(m); if (m.me !== undefined) { win.busy = true; win.doing = "Thinking"; } else if (m.step !== undefined) win.doing = "Thinking"; }
        } }
    }
    Process { id: mend; property string title; onExited: code => { win.mark(win.fixing, code ? "failed" : "ran"); win.fixing = ""; if (!win.busy) win.tell({ repaired: title, ok: code === 0 }); } }

    // Gemini's text in pieces: code in boxes, the rest as Markdown without HTML or pictures, so nothing is loaded from the internet
    function pieces(s) {
        const out = []; let code = null;
        for (const l of s.split("\n")) {
            if (/^\s*(```|~~~)/.test(l)) { if (code) { out.push({ code: true, t: code.join("\n") }); code = null; } else code = []; continue; }
            if (code) code.push(l); else if (out.length && !out[out.length - 1].code) out[out.length - 1].t += "\n" + l; else out.push({ code: false, t: l });
        }
        if (code) out.push({ code: true, t: code.join("\n") });
        return out.filter(p => p.t.trim()).map(p => p.code ? p : { code: false, t: p.t.trim().replace(/!\[/g, "[").replace(/<(?=[a-zA-Z\/!?])/g, "<\u2060") });
    }

    // one limit: how much of it is used, and when it starts anew
    component Meter: Column {
        id: meter
        property var m: ({ name: "", used: 0, resets: 0 })
        property bool brief: false
        property color ink: Theme.text
        property color faint: Theme.dim
        spacing: 5
        Item {
            width: parent.width; height: 16
            Label { anchors { left: parent.left; right: much.left; rightMargin: 8; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: meter.m.name + (meter.brief || !meter.m.resets ? "" : ", " + win.left(meter.m.resets)); color: meter.faint; font.pixelSize: Theme.px(12) }
            Label { id: much; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: Math.round(meter.m.used) + "% used"; color: meter.ink; font.pixelSize: Theme.px(12) }
        }
        Rectangle {
            width: parent.width; height: 6; radius: 3; color: Qt.alpha(meter.ink, 0.16)
            Rectangle { height: 6; radius: 3; width: Math.max(meter.m.used > 0 ? 6 : 0, parent.width * Math.min(100, meter.m.used) / 100); color: meter.m.used >= 90 ? Theme.critical : meter.ink === Theme.selectedText ? Theme.selectedText : Theme.accent; Behavior on width { Anim { type: Anim.FastSpatial } } }
        }
    }

    component Written: Column {
        id: written
        property string body
        readonly property var parts: win.pieces(body)
        spacing: 10
        Repeater {
            model: written.parts.length
            Rectangle {
                id: piece
                required property int index
                readonly property var p: written.parts[index] ?? { code: false, t: "" }
                width: written.width; height: said.implicitHeight + (p.code ? 24 : 0); radius: 16; color: p.code ? Theme.card : "transparent"
                TextEdit {
                    id: said
                    x: piece.p.code ? 16 : 0; y: piece.p.code ? 12 : 0; width: parent.width - 2 * x
                    readOnly: true; selectByMouse: true; activeFocusOnPress: false; wrapMode: piece.p.code ? TextEdit.WrapAnywhere : TextEdit.Wrap
                    textFormat: piece.p.code ? TextEdit.PlainText : TextEdit.MarkdownText
                    text: piece.p.t
                    color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                    font { family: piece.p.code ? "Iosevka Nerd Font" : Theme.textFont; pixelSize: Theme.px(piece.p.code ? 12 : 14); weight: Font.Medium }
                    onLinkActivated: l => { if (/^https?:\/\//.test(l)) Qt.openUrlExternally(l); }
                    HoverHandler { cursorShape: said.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                }
            }
        }
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => { if (nav.press(ev)) return; if (ev.key === Qt.Key_Escape) { if (win.choosing) win.choosing = false; else if (win.aside) win.aside = false; else if (win.page !== "chat") win.page = "chat"; else if (win.setup) win.setup = false; else if (win.busy) win.tell({ stop: true }); else Shell.assist = false; ev.accepted = true; } }

        Item {
            id: main
            anchors { fill: parent; leftMargin: win.wide ? side.width : 0 }
        Item {
            id: top
            x: 24; y: 20; width: parent.width - 48; height: 44
            Row {
                anchors { left: parent.left; right: picksRow.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 10
                IconButton { visible: !win.wide; implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "menu"; onClicked: win.aside = true }
                Label { width: parent.width - (win.wide ? 0 : 48); height: 38; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(18); text: win.page === "accounts" ? "Accounts and limits" : win.chats.find(c => c.id === win.chat)?.title ?? "New conversation" }
            }
            Row {
                id: picksRow
                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
                Btn { visible: win.ready && win.page === "chat"; implicitHeight: 38; radius: 19; color: Theme.card; icon: win.choosing ? "expand_less" : "expand_more"; word: win.modelName; onClicked: win.choosing = !win.choosing }
                IconButton { visible: win.key && win.google && win.page === "chat"; implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "key"; onClicked: { win.refused = ""; win.setup = !win.setup; } }
                Btn { visible: win.page === "accounts"; implicitHeight: 38; radius: 19; color: Theme.card; icon: "refresh"; word: "Check again"; onClicked: win.tell({ check: "now" }) }
                IconButton { visible: win.page === "accounts"; implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "close"; onClicked: win.page = "chat" }
            }
        }

        ListView {
            id: list
            anchors { top: top.bottom; topMargin: 14; bottom: foot.top; bottomMargin: 12; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            visible: !win.connect && win.page === "chat"
            clip: true; spacing: 12; boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 4000
            property bool stick: true
            function follow() { if (stick) Qt.callLater(positionViewAtEnd); }
            onMovementEnded: stick = atYEnd
            onContentHeightChanged: follow()
            model: log
            footer: Item {
                width: list.width; height: win.busy ? 46 : 0; visible: win.busy
                Cookie { id: spin; y: 14; width: 24; height: 24; color: Theme.accent; RotationAnimation on rotation { running: win.busy; from: 0; to: 360; duration: 2600; loops: Animation.Infinite } }
                Label { x: 36; anchors.verticalCenter: spin.verticalCenter; text: win.doing || "Writing"; color: Theme.dim }
            }
            delegate: Item {
                id: one
                required property int index
                required property string kind
                required property string body
                required property string more
                property bool open: false
                readonly property var card: kind === "command" || kind === "repair" || kind === "act" ? JSON.parse(more) : null
                readonly property string then: card ? win.states[card.id] ?? "" : ""
                width: list.width; height: load.height
                Enter { of: one; dy: 18 }
                Loader {
                    id: load
                    width: parent.width
                    sourceComponent: one.kind === "me" ? mine : one.kind === "text" ? text : one.kind === "step" ? step : one.kind === "note" ? small : one.kind === "error" ? oops : offer
                }
                Component {
                    id: mine
                    Item {
                        height: bubble.height
                        Rectangle {
                            id: bubble
                            anchors.right: parent.right
                            width: Math.min(parent.width * 0.8, q.implicitWidth + 36); height: q.height + 24; radius: 22; bottomRightRadius: 7; color: Theme.selected
                            Label { id: q; x: 18; y: 12; width: Math.min(one.width * 0.8 - 36, implicitWidth); wrapMode: Text.Wrap; text: one.body; color: Theme.selectedText; font.pixelSize: Theme.px(14) }
                        }
                    }
                }
                Component { id: text; Written { body: one.body } }
                Component { id: small; Label { text: one.body; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(11) } }
                Component {
                    id: step
                    Column {
                        spacing: 6
                        Rectangle {
                            width: words.implicitWidth + 62; height: 32; radius: one.open ? 10 : 16; color: Theme.card
                            Behavior on radius { Anim { type: Anim.FastSpatial } }
                            Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; text: "search_check"; size: 16; color: Theme.accent }
                            Label { id: words; x: 34; anchors.verticalCenter: parent.verticalCenter; text: one.body; color: Theme.variant; font.pixelSize: Theme.px(12) }
                            Icon { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 16; color: Theme.dim; rotation: one.open ? 180 : 0; Behavior on rotation { Anim { type: Anim.FastSpatial } } }
                            StateLayer { onClicked: { list.stick = false; one.open = !one.open; } }
                        }
                        Rectangle {
                            visible: one.open
                            width: one.width; height: Math.min(260, sent.implicitHeight + 58); radius: 16; color: Theme.card; clip: true
                            Label { x: 16; y: 10; text: "This was sent to " + win.to; color: Theme.dim; font.pixelSize: Theme.px(12) }
                            Flickable {
                                x: 16; y: 34; width: parent.width - 32; height: parent.height - 46; contentHeight: sent.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                                Label { id: sent; width: parent.width; wrapMode: Text.WrapAnywhere; text: one.open ? one.more : ""; font { family: "Iosevka Nerd Font"; pixelSize: Theme.px(11) } }
                            }
                        }
                    }
                }
                Component {
                    id: oops
                    Rectangle {
                        height: Math.max(56, wrong.implicitHeight + 28); radius: 20; color: Qt.tint(Theme.card, Qt.alpha(Theme.critical, 0.14))
                        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "error"; size: 20; filled: true; color: Theme.critical }
                        Label { id: wrong; anchors { left: parent.left; leftMargin: 50; right: act.left; rightMargin: 12; verticalCenter: parent.verticalCenter } wrapMode: Text.Wrap; text: one.body }
                        Btn { id: act; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } visible: one.more !== ""; width: visible ? implicitWidth : 0; word: one.more === "key" ? "Change key" : one.more === "login" ? "Sign in" : one.more === "limit" ? "Accounts" : "Choose model"; onClicked: if (one.more === "key") win.setup = true; else if (one.more === "login") win.tell({ login: true }); else if (one.more === "limit") win.page = "accounts"; else win.choosing = true }
                    }
                }
                Component {
                    id: offer
                    Rectangle {
                        id: deal
                        readonly property bool cmd: one.kind === "command"
                        height: inside.height + 32; radius: 24; color: Theme.card
                        Column {
                            id: inside
                            x: 18; y: 16; width: parent.width - 36; spacing: 12
                            Row {
                                spacing: 10
                                Icon { text: deal.cmd ? "terminal" : "build"; size: 20; color: one.card.risky ? Theme.critical : Theme.accent }
                                Label { width: inside.width - 30; wrapMode: Text.Wrap; text: deal.cmd || !one.card.note ? one.card.title : `${one.card.title}: ${one.card.note}`; bold: true; font.pixelSize: Theme.px(14) }
                            }
                            Rectangle {
                                visible: deal.cmd
                                width: parent.width; height: line.implicitHeight + 22; radius: 14; color: Theme.base
                                Label { id: line; x: 14; y: 11; width: parent.width - 28; wrapMode: Text.WrapAnywhere; text: one.card.command ?? ""; font { family: "Iosevka Nerd Font"; pixelSize: Theme.px(13) } }
                            }
                            Label { visible: !!one.card.risky; width: parent.width; wrapMode: Text.Wrap; color: Theme.critical; font.pixelSize: Theme.px(12); text: "This can delete things or is hard to undo, so there is no button to run it. Read it well before you copy it" }
                            Row {
                                spacing: 8
                                Btn {
                                    visible: deal.cmd ? !one.card.risky : true
                                    main: one.then === ""; icon: one.then === "" ? (deal.cmd ? "play_arrow" : "build") : one.then === "busy" ? "hourglass_top" : one.then === "ran" ? "check" : "error"
                                    word: one.then === "busy" ? "Working" : one.then === "ran" ? "Done" : one.then === "failed" ? "Did not work" : deal.cmd ? "Run in terminal" : one.card.word
                                    onClicked: {
                                        if (one.kind === "act") { if (one.then === "") { win.mark(one.card.id, "busy"); win.tell({ act: one.card.act, id: one.card.id, title: one.card.title }); } return; }
                                        if (one.then !== "" || win.fixing) return;
                                        win.mark(one.card.id, "busy");
                                        if (deal.cmd) { win.tell({ started: one.card.id }); Quickshell.execDetached(DefaultApps.terminal(["python3", "-I", win.script, "run", one.card.id, one.card.command])); }
                                        else { win.fixing = one.card.id; mend.title = one.card.word + " (" + one.card.title + ")"; mend.command = ["python3", "-I", Quickshell.shellPath("scripts/checkup.py"), "fix", one.card.id]; mend.running = true; }
                                    }
                                }
                                Btn { visible: deal.cmd && (one.then === "ran" || one.then === "failed") && !win.busy; main: true; icon: "send"; word: "Send the result"; onClicked: { win.busy = true; list.stick = true; win.tell({ result: one.card.id }); } }
                                Btn { visible: deal.cmd; icon: copied.running ? "check" : "content_copy"; word: copied.running ? "Copied" : "Copy"; onClicked: { Quickshell.execDetached(["wl-copy", "--", one.card.command]); copied.restart(); } Timer { id: copied; interval: 1400 } }
                            }
                        }
                    }
                }
            }
        }

        // nothing asked yet
        Column {
            visible: win.ready && !win.connect && log.count === 0 && !win.busy && win.page === "chat"
            anchors { left: list.left; right: list.right; verticalCenter: list.verticalCenter } spacing: 18
            Label { text: "What is not working?"; bold: true; font.pixelSize: Theme.px(26) }
            Grid {
                columns: 2; spacing: 10
                Repeater {
                    model: [{ i: "stethoscope", t: "Look over everything", n: "Check-up and logs, what matters first", q: "Look over my setup: run the check-up, read the logs of the shell, Hyprland and the system, and tell me what really needs attention, most important first." },
                        { i: "bug_report", t: "Something crashed", n: "Finds what stopped and why", q: "Something crashed or closed by itself a moment ago. Find out what it was and why." },
                        { i: "deployed_code_update", t: "Broken after an update", n: "Compares it with what was installed", q: "Something broke after the last update. Look at what was updated recently and what fails in the logs since then." },
                        { i: "code_blocks", t: "Help with my web projects", n: "Sites, errors, databases in Ararya Dev", q: "Look at my sites in Ararya Dev: what runs, what is broken according to the logs, and what I could do next." },
                        { i: "apps", t: "What can you do for me?", n: "Games, machines, sites, look", q: "What can you do in the Ararya apps on this computer? Look at what I have and give me a few examples that fit." },
                        { i: "speed", t: "Slow, hot or loud", n: "What keeps the computer busy", q: "My computer is slow, hot or loud. Find out what causes it." }]
                    Rectangle {
                        id: idea
                        required property var modelData
                        required property int index
                        width: (list.width - 10) / 2; height: 84; radius: hit.containsMouse ? 32 : 24; color: Theme.card
                        Behavior on radius { Anim { type: Anim.FastSpatial } }
                        Enter { of: idea; order: idea.index; zoom: 0.9 }
                        Icon { x: 22; anchors.verticalCenter: parent.verticalCenter; text: idea.modelData.i; size: 26; color: Theme.accent }
                        Column { x: 66; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Label { width: parent.width; elide: Text.ElideRight; text: idea.modelData.t; bold: true; font.pixelSize: Theme.px(14) }
                            Label { width: parent.width; elide: Text.ElideRight; text: idea.modelData.n; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                        StateLayer { id: hit; onClicked: win.ask(idea.modelData.q) }
                    }
                }
            }
            Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Logs and settings files it reads go to " + win.to + ". Your name, passwords, addresses and Wi-Fi names are taken out first, as far as they can be recognized. Click a step to see what was sent. Nothing on your computer changes until you press a button." }
        }

        // the key
        Column {
            visible: win.connect && win.page === "chat"
            anchors { left: list.left; right: list.right; verticalCenter: list.verticalCenter; leftMargin: 90; rightMargin: 90 } spacing: 16
            Label { text: win.key ? "Your API key" : win.google && win.account.id ? "A key for " + win.account.name : win.google ? "Connect Gemini" : win.engineName + " is not installed"; bold: true; font.pixelSize: Theme.px(26) }
            Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.variant; text: !win.google ? "Install it, or choose something else at the top right." : "The assistant uses Google Gemini with a key of your own. A key is free and has a limit per day. It is kept with your saved passwords." }
            Row {
                visible: win.google; width: parent.width; spacing: 10
                Field { id: secret; width: parent.width - save.width - 10; implicitHeight: 46; radius: 23; color: Theme.card; echoMode: TextInput.Password; hint: win.key ? "Paste a new key" : "Paste the key here"; wrong: win.refused !== ""; onSent: save.clicked() }
                Btn { id: save; implicitHeight: 46; radius: 23; main: true; icon: win.checking ? "hourglass_top" : "check"; word: win.checking ? "Checking" : "Save"; onClicked: if (secret.text.trim() && !win.checking) { win.refused = ""; win.checking = true; win.tell({ key: secret.text.trim() }); } }
            }
            Label { visible: win.refused !== ""; width: parent.width; wrapMode: Text.Wrap; color: Theme.critical; text: win.refused }
            Row {
                spacing: 8
                Btn { visible: win.google; icon: "open_in_new"; word: "Get a key from Google"; onClicked: Qt.openUrlExternally("https://aistudio.google.com/apikey") }
                Btn { visible: win.key && win.google; icon: "delete"; word: "Remove the key"; onClicked: { win.tell({ key: "" }); } }
                Btn { visible: win.key; word: "Back"; onClicked: win.setup = false }
            }
            Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); visible: win.google; text: "With a free key Google may use what you send to improve its products." }
            Item { width: 1; height: 4 }
            Label { visible: !win.key; text: "Or use what you already have"; bold: true; font.pixelSize: Theme.px(16) }
            Flow {
                visible: !win.key; width: parent.width; spacing: 8
                Repeater {
                    model: win.others
                    Btn { required property var modelData; implicitHeight: 42; radius: 21; main: modelData.have; icon: modelData.have ? "terminal" : "open_in_new"; word: modelData.have ? modelData.name : "Get " + modelData.name; onClicked: win.use(modelData) }
                }
            }
            Label { visible: !win.key; width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "They answer with your own account there. Here they have no shell and no files, only what the assistant may read." }
        }

        Rectangle {
            id: foot
            visible: !win.connect && win.page === "chat"; enabled: visible
            anchors { bottom: parent.bottom; bottomMargin: 20; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            height: Math.min(150, Math.max(56, input.implicitHeight + 34)); radius: 28; color: Theme.card
            border { width: input.activeFocus ? 1.5 : 0; color: Theme.accent }
            Flickable {
                id: pan
                anchors { left: parent.left; leftMargin: 22; right: go.left; rightMargin: 12; top: parent.top; topMargin: 17; bottom: parent.bottom; bottomMargin: 17 }
                contentHeight: input.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: input
                    width: pan.width; focus: true; wrapMode: TextEdit.Wrap; selectByMouse: true; textFormat: TextEdit.PlainText
                    color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                    font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium }
                    onCursorRectangleChanged: { if (cursorRectangle.y + cursorRectangle.height > pan.contentY + pan.height) pan.contentY = cursorRectangle.y + cursorRectangle.height - pan.height; else if (cursorRectangle.y < pan.contentY) pan.contentY = cursorRectangle.y; }
                    Keys.onPressed: ev => { if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && !(ev.modifiers & Qt.ShiftModifier)) { foot.send(); ev.accepted = true; } }
                }
                Label { visible: input.text === ""; text: "Describe it, or paste an error"; color: Theme.dim; font.pixelSize: Theme.px(14) }
            }
            function send() { if (win.busy || !input.text.trim()) return; list.stick = true; const q = input.text; input.text = ""; win.ask(q); }
            IconButton {
                id: go
                anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 8 }
                implicitWidth: 40; implicitHeight: 40; color: Theme.accent; tone: Theme.accentText
                icon: win.busy ? "stop" : "arrow_upward"
                onClicked: if (win.busy) win.tell({ stop: true }); else foot.send()
            }
        }

        // the models
        MouseArea { anchors.fill: parent; visible: win.choosing; onClicked: win.choosing = false }
        Rectangle {
            id: menu
            visible: opacity > 0; opacity: win.choosing ? 1 : 0; scale: win.choosing ? 1 : 0.92; transformOrigin: Item.TopRight
            Behavior on opacity { Anim { type: Anim.Effects } } Behavior on scale { Anim { type: Anim.FastSpatial } }
            anchors { top: top.bottom; topMargin: 6; right: parent.right; rightMargin: 24 }
            width: 320; height: Math.min(520, picks.contentHeight + 16); radius: 24; color: Theme.surface; clip: true
            ListView {
                id: picks
                anchors { fill: parent; margins: 8 } clip: true; boundsBehavior: Flickable.StopAtBounds
                model: win.models
                Connections { target: win; function onChoosingChanged() { if (win.choosing) picks.positionViewAtBeginning(); } }
                header: Column {
                    width: picks.width; spacing: 4; bottomPadding: 6
                    Label { x: 14; height: 28; verticalAlignment: Text.AlignVCenter; text: "Who answers"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Repeater {
                        model: win.engines
                        Rectangle {
                            id: who
                            required property var modelData
                            readonly property bool on: modelData.id === win.engine
                            width: picks.width; height: 44; radius: 16; color: on ? Theme.selected : "transparent"
                            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: who.modelData.id === "gemini" ? "auto_awesome" : "terminal"; size: 18; color: who.on ? Theme.selectedText : Theme.accent }
                            Label { x: 44; anchors.verticalCenter: parent.verticalCenter; text: who.modelData.name; color: who.on ? Theme.selectedText : who.modelData.have ? Theme.text : Theme.dim }
                            Label { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } visible: !who.modelData.have; text: "Get it"; color: Theme.accent; font.pixelSize: Theme.px(12) }
                            StateLayer { onClicked: win.use(who.modelData) }
                        }
                    }
                    Label { visible: win.models.length > 0; x: 14; height: 32; verticalAlignment: Text.AlignBottom; text: "Model"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool on: modelData.id === win.model
                    width: picks.width; height: 50; radius: 17; color: on ? Theme.selected : "transparent"
                    Column { x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter
                        Label { width: parent.width; elide: Text.ElideRight; text: modelData.name; color: parent.parent.on ? Theme.selectedText : Theme.text }
                        Label { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: modelData.id; color: Theme.dim; font.pixelSize: Theme.px(11) } }
                    StateLayer { onClicked: { win.tell({ model: modelData.id }); win.choosing = false; } }
                }
            }
        }

        // every account of every harness, with what is left
        ListView {
            id: book
            anchors { top: top.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            visible: win.page === "accounts"
            clip: true; spacing: 12; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 4000; bottomMargin: 20
            model: win.engines.length
            footer: Label { width: book.width; topPadding: 14; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "You switch accounts yourself. Each one keeps its own sign-in, in a folder only you can read, and the accounts you use in a terminal stay as they are." }
            delegate: Rectangle {
                id: maker
                required property int index
                readonly property var e: win.engines[index] ?? ({ accounts: [] })
                property bool adding: false
                width: book.width; height: inner.height + 32; radius: 24; color: Theme.card
                Column {
                    id: inner
                    x: 18; y: 16; width: parent.width - 36; spacing: 10
                    Item {
                        width: parent.width; height: 38
                        Icon { id: sign; anchors.verticalCenter: parent.verticalCenter; text: maker.e.id === "gemini" ? "auto_awesome" : "terminal"; size: 20; color: Theme.accent }
                        Label { anchors { left: sign.right; leftMargin: 12; verticalCenter: parent.verticalCenter } text: maker.e.name ?? ""; bold: true; font.pixelSize: Theme.px(15) }
                        Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } icon: !maker.e.have ? "open_in_new" : maker.adding ? "close" : "person_add"; word: !maker.e.have ? "Get it" : maker.adding ? "Cancel" : "Add account"; onClicked: { if (!maker.e.have) Qt.openUrlExternally(maker.e.site); else { maker.adding = !maker.adding; if (maker.adding) called.take(); else { called.text = ""; win.settle(); } } } }
                    }
                    Row {
                        visible: maker.adding; width: parent.width; spacing: 10
                        Field { id: called; width: parent.width - more.width - 10; implicitHeight: 42; radius: 21; color: Theme.base; hint: "A name for it, such as Work"; onSent: more.clicked() }
                        Btn { id: more; implicitHeight: 42; radius: 21; main: true; icon: maker.e.id === "gemini" ? "key" : "login"; word: maker.e.id === "gemini" ? "Add its key" : "Sign in"; onClicked: if (called.text.trim() && !win.busy) { win.tell({ add: [maker.e.id, called.text.trim()] }); called.text = ""; maker.adding = false; if (maker.e.id === "gemini") win.page = "chat"; else win.settle(); } }
                    }
                    Repeater {
                        model: maker.e.have ? maker.e.accounts.length : 0
                        Rectangle {
                            id: person
                            required property int index
                            readonly property var a: maker.e.accounts[index] ?? ({})
                            readonly property bool on: !!a.on && maker.e.id === win.engine
                            property bool sure: false
                            width: inner.width; height: lines.height + 28; radius: 18; color: on ? Theme.selected : Theme.base
                            Timer { running: person.sure; interval: 4000; onTriggered: person.sure = false }
                            Column {
                                id: lines
                                x: 18; y: 14; width: parent.width - 36; spacing: 10
                                Item {
                                    width: parent.width; height: 36
                                    Column {
                                        anchors { left: parent.left; right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                        Label { width: parent.width; elide: Text.ElideRight; text: person.a.name ?? ""; bold: true; color: person.on ? Theme.selectedText : Theme.text }
                                        Label { width: parent.width; elide: Text.ElideRight; visible: text !== ""; color: person.on ? Theme.selectedText : Theme.dim; opacity: person.on ? 0.8 : 1; font.pixelSize: Theme.px(12); text: person.a.checking ? "Checking" : person.a.in === false ? "Not signed in" : [person.a.who, person.a.plan].filter(x => x).join("  ·  ") }
                                    }
                                    Row {
                                        id: acts
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
                                        Btn { visible: maker.e.id !== "gemini" && person.a.in !== true && !person.a.checking; icon: "login"; word: "Sign in"; onClicked: win.tell({ login: [maker.e.id, person.a.id] }) }
                                        Btn { visible: !person.on; main: true; icon: "check"; word: "Use"; onClicked: { win.take(maker.e, person.a); if (maker.e.id === "gemini") win.page = "chat"; } }
                                        Label { visible: person.on; height: 36; verticalAlignment: Text.AlignVCenter; text: "In use"; color: Theme.selectedText; font.pixelSize: Theme.px(12) }
                                        Btn { visible: !!person.a.id; icon: "delete"; word: person.sure ? "Remove for good" : ""; onClicked: if (person.sure) win.tell({ remove: [maker.e.id, person.a.id] }); else person.sure = true }
                                    }
                                }
                                Repeater { model: person.a.limits ?? []; Meter { required property var modelData; width: lines.width; m: modelData; ink: person.on ? Theme.selectedText : Theme.text; faint: person.on ? Theme.selectedText : Theme.dim } }
                            }
                        }
                    }
                    Label { visible: !!maker.e.have && !maker.e.accounts.some(a => a.limits?.length) && text !== ""; width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: maker.e.limits ?? "" }
                }
            }
        }
        }

        // the conversations, and whose limit it is
        MouseArea { anchors.fill: parent; visible: win.aside && !win.wide; onClicked: win.aside = false }
        Rectangle {
            id: side
            width: 264; height: parent.height; x: win.wide || win.aside ? 0 : -width; color: Theme.card
            visible: x > -width
            Behavior on x { enabled: !win.wide; Anim { type: Anim.FastSpatial } }
            MouseArea { anchors.fill: parent }
            Rara { id: face; x: 18; y: 21; size: 40; mood: win.busy ? "work" : win.connect ? "idle" : "happy" }
            Label { anchors { left: face.right; leftMargin: 12; verticalCenter: face.verticalCenter } text: "Assistant"; bold: true; font.pixelSize: Theme.px(18) }
            Btn { id: anew; x: 14; y: 78; width: parent.width - 28; implicitHeight: 44; radius: 22; main: true; icon: "edit_square"; word: "New conversation"; onClicked: if (!win.busy) { win.page = "chat"; win.aside = false; win.states = {}; win.tell({ new: true }); input.forceActiveFocus(); } }
            ListView {
                id: past
                anchors { top: anew.bottom; topMargin: 10; bottom: purse.top; bottomMargin: 10; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: win.chats.length
                Label { visible: past.count === 0; width: parent.width; topPadding: 14; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "Your conversations will be here"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                delegate: Column {
                    id: old
                    required property int index
                    readonly property var c: win.chats[index] ?? ({ title: "", time: 0 })
                    readonly property string day: win.ago(c.time)
                    readonly property bool on: c.id === win.chat && win.page === "chat"
                    property bool sure: false
                    width: past.width
                    Label { visible: old.index === 0 || win.ago(win.chats[old.index - 1]?.time ?? 0) !== old.day; x: 12; height: 32; verticalAlignment: Text.AlignVCenter; text: old.day; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Rectangle {
                        width: parent.width; height: 40; radius: 20; color: old.on ? Theme.selected : "transparent"
                        StateLayer { id: over; onClicked: if (!win.busy) { win.page = "chat"; win.aside = false; if (old.c.id !== win.chat) { win.states = {}; list.stick = true; win.tell({ chat: old.c.id }); } } }
                        Label { x: 14; width: parent.width - 28 - (bin.visible ? 28 : 0); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: old.sure ? "Delete it for good?" : old.c.title; color: old.sure ? Theme.critical : old.on ? Theme.selectedText : Theme.text; font.pixelSize: Theme.px(13) }
                        Timer { running: old.sure; interval: 3500; onTriggered: old.sure = false }
                        IconButton { id: bin; anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } visible: old.sure || over.containsMouse || hoverBin.hovered; implicitWidth: 30; implicitHeight: 30; color: "transparent"; icon: old.sure ? "check" : "delete"; tone: old.sure ? Theme.critical : old.on ? Theme.selectedText : Theme.dim; onClicked: if (old.sure) win.tell({ forget: old.c.id }); else old.sure = true
                            HoverHandler { id: hoverBin } }
                    }
                }
            }
            Rectangle {
                id: purse
                anchors { bottom: parent.bottom; bottomMargin: 14; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: sum.height + 28; radius: 20; color: win.page === "accounts" ? Theme.selected : Theme.base
                readonly property color ink: win.page === "accounts" ? Theme.selectedText : Theme.text
                Column {
                    id: sum
                    x: 14; y: 14; width: parent.width - 28; spacing: 10
                    Item {
                        width: parent.width; height: 36
                        Icon { id: mark; anchors.verticalCenter: parent.verticalCenter; text: "account_circle"; size: 24; color: win.page === "accounts" ? Theme.selectedText : Theme.accent }
                        Column {
                            anchors { left: mark.right; leftMargin: 10; right: parent.right; verticalCenter: parent.verticalCenter }
                            Label { width: parent.width; elide: Text.ElideRight; text: win.engineName; bold: true; color: purse.ink; font.pixelSize: Theme.px(13) }
                            Label { width: parent.width; elide: Text.ElideRight; text: [win.account.name, win.account.in === false ? "not signed in" : win.account.plan].filter(x => x).join("  ·  "); color: win.page === "accounts" ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12) }
                        }
                    }
                    Repeater { model: (win.account.limits ?? []).slice(0, 2); Meter { required property var modelData; width: sum.width; m: modelData; brief: true; ink: purse.ink; faint: purse.ink } }
                }
                StateLayer { onClicked: { win.page = win.page === "accounts" ? "chat" : "accounts"; win.aside = false; } }
            }
        }
        Navigator { id: nav }
    }
}
