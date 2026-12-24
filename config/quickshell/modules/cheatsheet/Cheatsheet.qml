import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Daftar shortcut, dibaca langsung dari Hyprland setiap kali dibuka.
// Teksnya dari hyprland.lua: { description = "Kategori: keterangan" }
// Shortcut dengan keterangan dan modifier yang sama digabung jadi satu baris.
Scope {
    id: root
    property bool open: false
    property var groups: []
    onOpenChanged: if (open) binds.running = true
    Component.onCompleted: binds.running = true
    property real p: open ? 1 : 0
    Behavior on p { Anim { type: root.open ? Anim.Spatial : Anim.Effects; duration: (root.open ? 480 : 220) * Config.speed } }
    property string read

    readonly property var keyNames: ({
        left: "←", right: "→", up: "↑", down: "↓", Return: "Enter", Print: "PrtSc",
        Super_L: "Super", mouse_up: "Scroll", mouse_down: "Scroll", "mouse:272": "Left click", "mouse:273": "Right click",
        XF86AudioRaiseVolume: "Vol +", XF86AudioLowerVolume: "Vol −", XF86AudioMute: "Mute", XF86AudioMicMute: "Mic",
        XF86MonBrightnessUp: "Bright +", XF86MonBrightnessDown: "Bright −",
        XF86AudioNext: "Next", XF86AudioPrev: "Prev", XF86AudioPlay: "Play", XF86AudioPause: "Pause"
    })

    IpcHandler {
        target: "cheatsheet"
        function toggle(): void { root.open = !root.open; }
    }

    Connections {
        target: Shell
        function onCheatsheet() { root.open = true; }
    }

    function parse(json) {
        const cats = new Map();
        let binds = []; try { binds = JSON.parse(json); } catch (e) {}      // Hyprland did not answer
        for (const b of binds) {
            const keys = Binds.canon([...Binds.order.filter(m => b.modmask & Binds.bits[m]), b.key].join(" + "));
            if (Config.s.binds[keys] === false) continue;      // turned off in Settings
            const m = /^([^:]+):\s*(.+)$/.exec(b.description);
            const cat = m ? m[1] : "Other";
            const desc = m ? m[2] : (b.description || b.dispatcher.replace(/^HL\.Dispatcher\((.*)\)$/, "$1"));
            const mods = [[b.key === "Super_L" ? 0 : 64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]].filter(x => b.modmask & x[0]).map(x => x[1]);
            if (!cats.has(cat)) cats.set(cat, new Map());
            const rows = cats.get(cat);
            const id = b.modmask + desc;
            if (!rows.has(id)) rows.set(id, { desc, mods, keys: [] });
            const key = keyNames[b.key] ?? (b.key || "code " + b.keycode);
            if (!rows.get(id).keys.includes(key)) rows.get(id).keys.push(key);
        }
        return [...cats].map(([name, rows]) => ({
            name,
            rows: [...rows.values()].map(r => {
                const digits = r.keys.length > 2 && r.keys.every(k => /^\d$/.test(k));
                return { desc: r.desc, caps: [...r.mods, digits ? r.keys[0] + "–" + r.keys[r.keys.length - 1] : r.keys.join(" ")] };
            })
        }));
    }
    // bagi kategori ke kolom yang paling pendek
    function columns(n) {
        const cols = Array.from({ length: n }, () => ({ size: 0, items: [] }));
        for (const g of [...groups].sort((a, b) => b.rows.length - a.rows.length)) {
            const c = cols.reduce((a, b) => b.size < a.size ? b : a);
            c.items.push(g);
            c.size += g.rows.length + 2;
        }
        return cols.map(c => c.items);
    }

    Process {
        id: binds
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: if (text !== root.read) { root.read = text; root.groups = root.parse(text); } }
    }

    LazyLoader {
        active: root.open || root.p > 0.001
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: Qt.rgba(0, 0, 0, 0.4 * Math.min(1, root.p))
            WlrLayershell.namespace: "quickshell-cheatsheet"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            MouseArea { anchors.fill: parent; onClicked: root.open = false }

            Rectangle {
                id: box
                readonly property int count: width > 1000 ? 3 : (width > 660 ? 2 : 1)
                anchors.centerIn: parent
                width: Math.min(1200, parent.width - 80)
                height: Math.min(view.contentHeight + 88, parent.height - 100)
                radius: Theme.radius
                color: Theme.base
                border { width: 1; color: Theme.line }
                focus: true
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Escape) root.open = false;
                    else if (ev.key === Qt.Key_Down) view.flick(0, -900);
                    else if (ev.key === Qt.Key_Up) view.flick(0, 900);
                    else return;
                    ev.accepted = true;
                }
                scale: 0.86 + 0.14 * root.p
                opacity: Math.min(1, root.p * 1.6)
                transform: Translate { y: 60 * (1 - root.p) }
                MouseArea { anchors.fill: parent }

                Label {
                    id: title
                    anchors { top: parent.top; left: parent.left; margins: 24 }
                    text: "Shortcuts"
                    color: Theme.accent
                    font.pixelSize: Theme.px(17); bold: true
                }
                Label {
                    anchors { right: parent.right; rightMargin: 24; verticalCenter: title.verticalCenter }
                    text: "Esc to close"
                    color: Theme.dim
                    font.pixelSize: Theme.px(12)
                }

                Flickable {
                    id: view
                    anchors { top: title.bottom; topMargin: 18; left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; bottomMargin: 24 }
                    clip: true
                    contentHeight: cols.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: cols
                        spacing: 32
                        Repeater {
                            model: root.columns(box.count)
                            Column {
                                id: col
                                required property var modelData
                                required property int index
                                width: (view.width - cols.spacing * (box.count - 1)) / box.count
                                spacing: 20
                                Repeater {
                                    model: col.modelData
                                    Column {
                                        id: group
                                        required property var modelData
                                        required property int index
                                        Enter { of: group; order: 2 + group.index * 2 + col.index; dy: 34; zoom: 0.94; tilt: -40 }
                                        width: col.width
                                        spacing: 6
                                        Label {
                                            text: group.modelData.name
                                            color: Theme.accent
                                            bottomPadding: 2
                                            font.pixelSize: Theme.px(13); bold: true
                                        }
                                        Repeater {
                                            model: group.modelData.rows
                                            Item {
                                                id: line
                                                required property var modelData
                                                width: group.width
                                                height: Math.max(24, label.implicitHeight)
                                                Label {
                                                    id: label
                                                    anchors { left: parent.left; right: caps.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                                    wrapMode: Text.WordWrap
                                                    text: line.modelData.desc
                                                    color: Theme.text
                                                    font.pixelSize: Theme.px(12)
                                                }
                                                Row {
                                                    id: caps
                                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                    spacing: 4
                                                    Repeater {
                                                        model: line.modelData.caps
                                                        Rectangle {
                                                            id: cap
                                                            required property string modelData
                                                            width: Math.max(24, capText.implicitWidth + 14)
                                                            height: 22
                                                            radius: 5
                                                            color: Theme.surface
                                                            border { width: 1; color: Theme.line }
                                                            Label {
                                                                id: capText
                                                                anchors.centerIn: parent
                                                                text: cap.modelData
                                                                color: Theme.accent
                                                                font.pixelSize: Theme.px(11)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
