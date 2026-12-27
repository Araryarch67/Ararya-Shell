import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.components
import qs.modules.auth
import qs.modules.settings

// Mistakes in the Hyprland config, in place of Hyprland's own red bar.
// hyprland.lua turns that bar off only while the shell runs, so mistakes are never hidden.
Scope {
    id: root
    property var list: []          // [{ file, line, text }]
    property bool open: false
    property bool alive: false
    readonly property string home: Quickshell.env("HOME")
    onOpenChanged: if (open) { gone.stop(); alive = true; } else gone.start()
    Timer { id: gone; interval: 320 * Config.speed + 30; onTriggered: root.alive = false }
    // at once: Hyprland forgets the mistakes with the next "hyprctl eval"
    function look() { ask.running = false; ask.running = true; }
    Component.onCompleted: look()
    Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "configreloaded") root.look(); } }
    Process {
        id: ask
        command: ["sh", "-c", "e=$(hyprctl configerrors); printf '%s\\n' \"$e\"; [ -z \"$(printf %s \"$e\" | tr -d '[:space:]')\" ] || hyprctl seterror disable >/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const l of text.split("\n").map(x => x.trim()).filter(x => x && !/^(no errors|ok)$/i.test(x) && !/^stack traceback|^no (field|file) |from file '[^']*':$/.test(x))) {
                    const m = /(\/[^\s:]+\.(?:lua|conf)):(\d+):\s*(.*)$/.exec(l);
                    // a long path arrives with its start cut off
                    if (m && l.startsWith("...")) m[1] = root.home + "/.config/hypr/" + m[1].split("/hypr/").pop();
                    if (m && !/^in (function|main chunk|local|upvalue)/.test(m[3])) out.push({ file: m[1], line: Number(m[2]), text: m[3] || l });
                    else if (!m && !/^\[C\]:|^\.\.\./.test(l)) { if (out.length && /^\s*[\^~|]/.test(l)) continue; out.push({ file: "", line: 0, text: l }); }
                }
                root.list = out.filter((e, i) => out.findIndex(o => o.file === e.file && o.line === e.line && o.text === e.text) === i);
                root.open = root.list.length > 0;
            }
        }
    }
    function edit(e) {
        Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'e=$(command -v nvim || command -v vim || command -v nano); case "$e" in *nano) exec "$e" "+$2" "$1";; *) exec "$e" "+$2" -- "$1";; esac', "sh", e.file || home + "/.config/hypr/hyprland.lua", String(e.line || 1)]));
    }
    LazyLoader {
        active: root.alive
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors { top: true }
            margins.top: 18
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            implicitWidth: 640; implicitHeight: Math.max(1, card.height + 20)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "ararya-errors"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: card }
            Rectangle {
                id: card
                property bool made: false
                property real p: made && root.open ? 1 : 0
                Component.onCompleted: made = true
                Behavior on p { Anim { type: root.open ? Anim.Spatial : Anim.Accel; duration: (root.open ? 620 : 240) * Config.speed } }
                x: 10; y: 6 - (1 - p) * (height + 40)
                width: parent.width - 20; height: body.implicitHeight + 40; radius: 30
                opacity: Math.min(1, p * 1.8)
                color: Theme.base
                border { width: 1; color: Qt.alpha(Theme.critical, 0.5) }
                Column {
                    id: body
                    x: 20; y: 20; width: parent.width - 40; spacing: 14
                    Item {
                        width: parent.width; height: 52
                        Cookie { id: badge; width: 52; height: 52; color: Qt.alpha(Theme.critical, 0.22); NumberAnimation on rotation { from: 0; to: 360; duration: 18000; loops: Animation.Infinite; running: root.open && !Config.calm } }
                        Icon { anchors.centerIn: badge; text: "code_off"; filled: true; size: 24; color: Theme.critical }
                        Column {
                            anchors { left: badge.right; leftMargin: 14; right: parent.right; verticalCenter: parent.verticalCenter } spacing: 2
                            Label { bold: true; font.pixelSize: Theme.px(18); text: root.list.length > 1 ? root.list.length + " mistakes in the Hyprland config" : "A mistake in the Hyprland config" }
                            Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; text: "What comes after it may not work. This goes away once it is fixed." }
                        }
                    }
                    Flickable {
                        width: parent.width; height: Math.min(contentHeight, 320); contentHeight: rows.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: rows
                            width: parent.width; spacing: 6
                            Repeater {
                                model: root.list
                                Rectangle {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    Enter { of: row; order: row.index + 1 }
                                    width: rows.width; height: words.implicitHeight + 24; radius: 18; color: Theme.card
                                    Column {
                                        id: words
                                        anchors { left: parent.left; leftMargin: 16; right: go.left; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 3
                                        Label { width: parent.width; elide: Text.ElideMiddle; visible: row.modelData.file !== ""; color: Theme.critical; bold: true; font.pixelSize: Theme.px(12); text: row.modelData.file.replace(root.home, "~") + ", line " + row.modelData.line }
                                        Label { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 5; elide: Text.ElideRight; text: row.modelData.text; font.family: Theme.iconFont; font.pixelSize: Theme.px(13) }
                                    }
                                    Icon { id: go; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: "edit"; color: Theme.variant; size: 19 }
                                    StateLayer { onClicked: root.edit(row.modelData) }
                                }
                            }
                        }
                    }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Btn { icon: "content_copy"; word: "Copy"; color: Theme.card; onClicked: Quickshell.execDetached(["wl-copy", "--", root.list.map(e => (e.file ? e.file + ":" + e.line + ": " : "") + e.text).join("\n")]) }
                        Btn { icon: "refresh"; word: "Check again"; color: Theme.card; onClicked: Quickshell.execDetached(["hyprctl", "reload"]) }
                        Btn { main: true; word: "Hide"; onClicked: root.open = false }
                    }
                }
            }
        }
    }
}
