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
    property size fit: Shell.room(860, 740)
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
    readonly property string engineName: engines.find(e => e.id === engine)?.name ?? "Gemini"
    function use(e) { if (busy) return; if (!e.have) { Qt.openUrlExternally(e.site); return; } setup = false; tell({ engine: e.id }); if (e.id !== "gemini") choosing = false; }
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

    function tell(o) { engine.write(JSON.stringify(o) + "\n"); }
    function ask(q) { q = q.trim(); if (!q || busy || !ready) return; if (!key) { setup = true; return; } busy = true; doing = "Thinking"; tell({ ask: q }); }
    function row(e) { return { kind: e.me !== undefined ? "me" : e.text !== undefined ? "text" : e.step !== undefined ? "step" : e.card ? e.card.kind : "error", body: e.me ?? e.text ?? e.step ?? e.card?.title ?? e.error ?? "", more: e.sent ?? (e.card ? JSON.stringify(e.card) : e.act ?? "") }; }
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
        id: engine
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
            else if (m.doing !== undefined) win.doing = m.doing;
            else if (m.done) { win.busy = false; win.doing = ""; }
            else if (m.open) Quickshell.execDetached(DefaultApps.terminal(m.open));
            else if (m.saved) { win.setup = false; win.refused = ""; secret.text = ""; }
            else if (m.refused) win.refused = m.refused;
            else if (m.ran) win.mark(m.ran, m.code === 0 ? "ran" : "failed");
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
        anchors.fill: parent
        focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => { if (nav.press(ev)) return; if (ev.key === Qt.Key_Escape) { if (win.choosing) win.choosing = false; else if (win.setup) win.setup = false; else if (win.busy) win.tell({ stop: true }); else Shell.assist = false; ev.accepted = true; } }

        Item {
            id: top
            x: 24; y: 20; width: parent.width - 48; height: 52
            Rara { size: 42; mood: win.busy ? "work" : win.connect ? "idle" : "happy" }
            Column {
                x: 60; anchors.verticalCenter: parent.verticalCenter
                Label { text: "Ararya Assistant"; bold: true; font.pixelSize: Theme.px(20) }
                Label { text: "Reads the logs, so you do not have to"; color: Theme.dim; font.pixelSize: Theme.px(12) }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
                Btn { visible: win.ready; implicitHeight: 38; radius: 19; color: Theme.card; icon: win.choosing ? "expand_less" : "expand_more"; word: win.modelName; onClicked: win.choosing = !win.choosing }
                IconButton { visible: win.key && win.google; implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "key"; onClicked: { win.refused = ""; win.setup = !win.setup; } }
                IconButton { visible: log.count > 0; implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "edit_square"; onClicked: if (!win.busy) { win.states = {}; win.tell({ new: true }); } }
            }
        }

        ListView {
            id: list
            anchors { top: top.bottom; topMargin: 14; bottom: foot.top; bottomMargin: 12; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            visible: !win.connect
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
                readonly property var card: kind === "command" || kind === "repair" ? JSON.parse(more) : null
                readonly property string then: card ? win.states[card.id] ?? "" : ""
                width: list.width; height: load.height
                Enter { of: one; dy: 18 }
                Loader {
                    id: load
                    width: parent.width
                    sourceComponent: one.kind === "me" ? mine : one.kind === "text" ? text : one.kind === "step" ? step : one.kind === "error" ? oops : offer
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
                        Btn { id: act; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } visible: one.more !== ""; width: visible ? implicitWidth : 0; word: one.more === "key" ? "Change key" : one.more === "login" ? "Sign in" : "Choose model"; onClicked: if (one.more === "key") win.setup = true; else if (one.more === "login") win.tell({ login: true }); else win.choosing = true }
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
                                Label { width: inside.width - 30; wrapMode: Text.Wrap; text: deal.cmd ? one.card.title : `${one.card.title}: ${one.card.note}`; bold: true; font.pixelSize: Theme.px(14) }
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
            visible: win.ready && !win.connect && log.count === 0 && !win.busy
            anchors { left: list.left; right: list.right; verticalCenter: list.verticalCenter } spacing: 18
            Label { text: "What is not working?"; bold: true; font.pixelSize: Theme.px(26) }
            Grid {
                columns: 2; spacing: 10
                Repeater {
                    model: [{ i: "stethoscope", t: "Look over everything", n: "Check-up and logs, what matters first", q: "Look over my setup: run the check-up, read the logs of the shell, Hyprland and the system, and tell me what really needs attention, most important first." },
                        { i: "bug_report", t: "Something crashed", n: "Finds what stopped and why", q: "Something crashed or closed by itself a moment ago. Find out what it was and why." },
                        { i: "deployed_code_update", t: "Broken after an update", n: "Compares it with what was installed", q: "Something broke after the last update. Look at what was updated recently and what fails in the logs since then." },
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
            visible: win.connect
            anchors { left: list.left; right: list.right; verticalCenter: list.verticalCenter; leftMargin: 90; rightMargin: 90 } spacing: 16
            Label { text: win.key ? "Your API key" : win.google ? "Connect Gemini" : win.engineName + " is not installed"; bold: true; font.pixelSize: Theme.px(26) }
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
            visible: !win.connect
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
        Navigator { id: nav }
    }
}
