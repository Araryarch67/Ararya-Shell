import QtQuick
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// A Wi-Fi network as a code: a phone that looks at it joins by itself. Drawn by qrencode, which reads the password from stdin
Item {
    id: root
    property string ssid
    property string sec: "psk"
    property string password
    property bool hidden: false
    property var rows: []
    property bool lacks: false
    readonly property string words: { const q = s => s.replace(/([\\;,:"])/g, "\\$1"); return `WIFI:T:${sec === "wep" ? "WEP" : ["open", "owe"].includes(sec) ? "nopass" : "WPA"};S:${q(ssid)};` + (password ? `P:${q(password)};` : "") + (hidden ? "H:true;" : "") + ";"; }
    onWordsChanged: Qt.callLater(draw)
    Component.onCompleted: draw()
    function draw() { if (!ssid || make.running) return; rows = []; make.stdinEnabled = true; make.running = true; }
    width: parent?.width ?? 0; height: lacks ? 56 : 236
    Process {
        id: make
        command: ["sh", "-c", "command -v qrencode >/dev/null || exit 127; exec qrencode -t ASCII -m 0 -l M -o -"]
        onStarted: { write(root.words); stdinEnabled = false; }
        stdout: StdioCollector { onStreamFinished: root.rows = text.split("\n").filter(l => l.length).map(l => l.match(/../g)?.map(c => c === "##") ?? []) }
        onExited: code => root.lacks = code === 127
    }
    Connections { target: Jobs; function onEnded(j) { if (root.lacks) root.draw(); } }
    SetRow { visible: root.lacks; title: "A code for phones"; note: "Needs the small package qrencode"; Btn { icon: "download"; word: "Install"; onClicked: Jobs.install("Wi-Fi codes", ["qrencode"]) } }
    // always dark on white: that is what cameras look for
    Rectangle {
        id: paper
        visible: root.rows.length > 0; x: 20; y: 8; width: 212; height: 212; radius: 18; color: "white"
        Canvas {
            anchors.centerIn: parent; width: 180; height: 180
            readonly property var rows: root.rows
            onRowsChanged: requestPaint()
            onPaint: { const c = getContext("2d"), n = rows.length; c.reset(); if (!n) return; const s = width / n; c.fillStyle = "black"; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (rows[y][x]) c.fillRect(Math.floor(x * s), Math.floor(y * s), Math.ceil(s), Math.ceil(s)); }
        }
    }
    Column {
        visible: paper.visible
        anchors { left: paper.right; leftMargin: 22; right: parent.right; rightMargin: 20; verticalCenter: paper.verticalCenter } spacing: 6
        Label { width: parent.width; elide: Text.ElideRight; text: root.ssid; bold: true; font.pixelSize: Theme.px(17) }
        Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; text: "Point the camera of a phone at it to join. Whoever sees the code can use this network." }
    }
}
