import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// A look inside a file, like space on a Mac: arrows go to the next one, Enter opens it, space or Esc closes (scripts/look.py)
FloatingWindow {
    id: win
    title: "Ararya Look"
    color: Theme.base
    property size fit: Shell.room(1040, 720)
    Component.onCompleted: { fit = fit; load(Shell.look); }
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit   // a fixed size makes Hyprland float it
    onClosed: Shell.look = ""
    property var f: ({ kind: "", name: "", path: "" })
    property string wanted
    property int page: 1
    property var sheets: ({})
    readonly property string script: Quickshell.shellPath("scripts/look.py")
    readonly property bool plays: f.kind === "video" || f.kind === "audio"
    Connections { target: Shell; function onLookChanged() { if (Shell.look) win.load(Shell.look); } }
    function load(p) { if (!p) return; wanted = p; if (!ask.running) go(); }
    function go() { ask.at = wanted; ask.command = ["python3", "-I", script, wanted]; ask.running = true; }
    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
    function size(b) { const u = ["bytes", "KB", "MB", "GB", "TB"]; let i = 0; while (b >= 1000 && i < 4) { b /= 1000; i++; } return (b >= 100 || i < 2 ? Math.round(b) : b.toFixed(1)) + " " + u[i]; }
    function turn(n) { const to = Math.max(1, Math.min(f.pages ?? 1, page + n)); if (to === page) return; page = to; if (!sheets[to]) sheet.fetch(); }
    property string told
    function copy() { if (body.item?.chosen) Quickshell.clipboardText = body.item.chosen; else Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", url(f.path)]); told = body.item?.chosen ? "Copied" : "File copied. Paste it in a folder or a chat"; hush.restart(); }
    Timer { id: hush; interval: 2500; onTriggered: win.told = "" }
    function close() { Shell.look = ""; }
    function openIt() { Quickshell.execDetached(["xdg-open", f.path]); close(); }
    Process {
        id: ask
        property string at
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); win.page = 1; win.sheets = d.kind === "pdf" ? { 1: d.file } : {}; win.f = d; } catch (e) { win.f = { kind: "none", name: "", path: ask.at, why: "It can not be read" }; } } }
        onExited: if (win.wanted !== at) Qt.callLater(win.go)
    }
    Process {
        id: sheet
        property string of
        function fetch() { if (running) return; of = win.f.path; command = ["python3", "-I", win.script, "page", win.f.path, win.page]; running = true; }
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (sheet.of === win.f.path) win.sheets = Object.assign({}, win.sheets, { [d.n]: d.file }); } catch (e) {} } }
        onExited: if (win.f.kind === "pdf" && win.sheets[win.page] === undefined) Qt.callLater(fetch)
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onPressed: ev => {
            const k = ev.key, pdf = win.f.kind === "pdf"; ev.accepted = true;
            if (k === Qt.Key_Escape || k === Qt.Key_Space) win.close();
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.openIt();
            else if (k === Qt.Key_Left) { if (win.f.before) win.load(win.f.before); }
            else if (k === Qt.Key_Right) { if (win.f.after) win.load(win.f.after); }
            else if (pdf && (k === Qt.Key_Down || k === Qt.Key_PageDown)) win.turn(1);
            else if (pdf && (k === Qt.Key_Up || k === Qt.Key_PageUp)) win.turn(-1);
            else if (k === Qt.Key_Down || k === Qt.Key_PageDown) body.item?.move?.(k === Qt.Key_Down ? 60 : 500);
            else if (k === Qt.Key_Up || k === Qt.Key_PageUp) body.item?.move?.(k === Qt.Key_Up ? -60 : -500);
            else if (k === Qt.Key_C && (ev.modifiers & Qt.ControlModifier)) win.copy();
            else if (k === Qt.Key_P && win.plays) body.item?.item?.toggle();
            else ev.accepted = false;
        }
        Column {
            x: 24; y: 16; width: parent.width - 48 - tools.width - 16; spacing: 1
            Label { width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText; text: win.f.name; bold: true; font.pixelSize: Theme.px(18) }
            Label {
                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(12)
                text: [win.f.size >= 0 ? win.size(win.f.size) : "", win.f.kind === "image" && pic(body.item) || win.f.shape || "", win.f.kind === "pdf" ? `page ${win.page} of ${win.f.pages}` : "", win.f.kind === "list" ? `${win.f.total} inside` : "", win.f.lines ? win.f.lines + (win.f.cut ? "+" : "") + " lines" : "", win.f.time ? Qt.formatDateTime(new Date(win.f.time), "d MMM yyyy, HH:mm") : ""].filter(x => x).join(" · ")
                function pic(i) { return i && i.wide > 0 ? `${i.wide} × ${i.high}` : ""; }
            }
        }
        Row {
            id: tools
            anchors { right: parent.right; rightMargin: 18 } y: 18; spacing: 6
            Label { anchors.verticalCenter: parent.verticalCenter; visible: (win.f.of ?? 0) > 1; text: `${win.f.at} / ${win.f.of}`; color: Theme.dim; font.pixelSize: Theme.px(12); rightPadding: 6 }
            IconButton { icon: "chevron_left"; opacity: win.f.before ? 1 : 0.3; onClicked: if (win.f.before) win.load(win.f.before) }
            IconButton { icon: "chevron_right"; opacity: win.f.after ? 1 : 0.3; onClicked: if (win.f.after) win.load(win.f.after) }
            Label { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; text: win.told; color: Theme.accent; font.pixelSize: Theme.px(12) }
            IconButton { icon: "content_copy"; onClicked: win.copy() }
            IconButton { icon: "folder_open"; onClicked: { Quickshell.execDetached(["busctl", "--user", "call", "org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1", "ShowItems", "ass", "1", win.url(win.f.path), ""]); win.close(); } }
            IconButton { icon: "open_in_new"; tone: Theme.accent; onClicked: win.openIt() }
            IconButton { icon: "close"; onClicked: win.close() }
        }
        Rectangle {
            id: room
            x: 16; y: 72; width: parent.width - 32; height: parent.height - y - 16; radius: 20; color: Theme.card; clip: true
            Loader {
                id: body
                anchors.fill: parent
                sourceComponent: ({ video: movie, audio: movie, image: picture, pdf: paper, text: words, list: names, font: letters, none: nothing })[win.f.kind] ?? null
            }
        }
    }

    Component { id: movie; Loader { property var f: win.f; source: "Player.qml" } }      // the player is only loaded for those
    Component {
        id: picture
        Item {
            readonly property int wide: still.implicitWidth
            readonly property int high: still.implicitHeight
            AnimatedImage { visible: !!win.f.moves; anchors { fill: parent; margins: 14 } fillMode: Image.PreserveAspectFit; source: win.f.moves ? win.url(win.f.file) : ""; cache: false }
            Image {
                id: still
                visible: !win.f.moves; anchors { fill: parent; margins: 14 } fillMode: sourceSize.width && implicitWidth <= width && implicitHeight <= height && !/\.svg$/i.test(win.f.name) ? Image.Pad : Image.PreserveAspectFit
                source: win.url(win.f.file); asynchronous: true; cache: false; autoTransform: true; mipmap: true
            }
            Label { visible: still.status === Image.Error; anchors.centerIn: parent; text: "This picture can not be shown"; color: Theme.dim }
        }
    }
    Component {
        id: paper
        Item {
            Image { anchors { fill: parent; margins: 14 } fillMode: Image.PreserveAspectFit; source: win.url(win.sheets[win.page] ?? ""); asynchronous: true; cache: false; mipmap: true }
            Row {
                visible: win.f.pages > 1; anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter } spacing: 6
                Rectangle { width: 84; height: 38; radius: 19; color: Theme.surface; Row { anchors.centerIn: parent; IconButton { icon: "expand_less"; onClicked: win.turn(-1) } IconButton { icon: "expand_more"; onClicked: win.turn(1) } } }
            }
            WheelHandler { onWheel: ev => win.turn(ev.angleDelta.y < 0 ? 1 : -1) }
        }
    }
    Component {
        id: words
        Flickable {
            id: flick
            readonly property string chosen: t.selectedText
            function move(d) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + d)); }
            contentWidth: win.f.prose ? width : Math.max(width, t.implicitWidth + 40); contentHeight: t.implicitHeight + 36; boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: t
                x: 20; y: 18; width: win.f.prose ? flick.width - 40 : undefined; wrapMode: win.f.prose ? TextEdit.Wrap : TextEdit.NoWrap
                readOnly: true; selectByMouse: true; activeFocusOnPress: false; textFormat: TextEdit.PlainText; text: win.f.text ?? ""; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                font { family: win.f.prose ? Theme.textFont : Config.s.termFont; pixelSize: Theme.px(13) }
            }
        }
    }
    Component {
        id: names
        ListView {
            function move(d) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + d)); }
            topMargin: 10; bottomMargin: 10; boundsBehavior: Flickable.StopAtBounds; model: win.f.items ?? []
            delegate: Item {
                id: line
                required property var modelData
                width: ListView.view?.width ?? 0; height: 34
                Icon { x: 20; anchors.verticalCenter: parent.verticalCenter; text: line.modelData.dir ? "folder" : "draft"; size: 18; color: line.modelData.dir ? Theme.accent : Theme.dim }
                Label { x: 50; width: parent.width - 70; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: line.modelData.name }
            }
            Label { visible: win.f.total === 0; anchors.centerIn: parent; text: "It is empty"; color: Theme.dim }
        }
    }
    Component {
        id: letters
        Column {
            topPadding: 40; spacing: 22
            FontLoader { id: face; source: win.url(win.f.file) }
            Repeater { model: [["Aa Bb Cc 123", 72], ["Sphinx of black quartz, judge my vow", 34], ["abcdefghijklmnopqrstuvwxyz", 24], ["ABCDEFGHIJKLMNOPQRSTUVWXYZ", 24], ["0123456789 .,:;!? @#$%&*() {}[]", 24]]; Text { required property var modelData; x: 40; width: room.width - 80; elide: Text.ElideRight; text: modelData[0]; font { family: face.name; pixelSize: modelData[1] } color: Theme.text } }
        }
    }
    Component {
        id: nothing
        Item {
            Column {
                anchors.centerIn: parent; spacing: 10
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "draft"; size: 64; color: Theme.dim }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.f.why || "There is no preview for this kind of file"; color: Theme.variant; font.pixelSize: Theme.px(14) }
                Label { anchors.horizontalCenter: parent.horizontalCenter; visible: text !== ""; text: win.f.type ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
            }
        }
    }
}
