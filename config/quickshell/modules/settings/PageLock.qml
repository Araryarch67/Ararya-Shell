import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components

// Lock screen looks: the built-in one and the themes of qylock
Column {
    id: root
    spacing: 18
    property var themes: []
    property string now: ""
    property string login: ""
    property string busy: ""
    property string error: ""
    property string shown: ""        // theme whose actions are open
    readonly property string script: Quickshell.shellPath("scripts/qylock.py")
    readonly property var chosen: themes.find(t => t.id === now) ?? null
    function run(verb, name) { if (work.running) return; error = ""; busy = name || "builtin"; work.command = verb === "login" ? ["pkexec", "python3", "-I", script, verb, name] : ["python3", "-I", script, verb, name]; work.running = true; }
    Process {
        id: look
        running: true
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); root.themes = d.themes; root.now = d.now; root.login = d.login; } catch (e) {} } }
        stderr: StdioCollector { id: lookSaid }
        onExited: code => { if (code !== 0) root.error = "Could not get the list of themes. Is there an internet connection?"; }
    }
    Process {
        id: work
        stderr: StdioCollector { id: said }
        onExited: code => { root.busy = ""; if (code !== 0 && code !== 126) root.error = said.text.trim().split("\n").pop() || "That did not work"; look.running = true; }
    }

    Group {
        title: "Lock screen"
        SetRow {
            title: root.chosen ? root.chosen.name : "Ararya (built in)"
            note: "Super + L locks the screen. If a theme misbehaves, F12 switches to the built-in one."
            Btn { icon: "lock"; word: "Try it"; onClicked: Quickshell.execDetached(["loginctl", "lock-session"]) }
        }
        SetRow {
            visible: !!root.chosen
            title: "Login screen"
            note: root.chosen && root.login === root.chosen.id.split("/").pop() ? "Uses the same theme" : "Use this theme there too. Asks for your password."
            Btn { visible: !!root.chosen && root.login !== root.chosen.id.split("/").pop(); icon: "login"; word: root.busy !== "" ? "Working" : "Use it there"; onClicked: root.run("login", root.now) }
            Icon { visible: !!root.chosen && root.login === root.chosen.id.split("/").pop(); text: "check_circle"; size: 24; color: Theme.accent }
        }
    }
    Label { visible: text !== ""; leftPadding: 18; width: root.width; wrapMode: Text.WordWrap; text: root.error; color: Theme.critical }
    Group {
        title: root.themes.length ? `Themes from qylock (${root.themes.length})` : "Getting the themes"
        Grid {
            id: grid
            x: 14; topPadding: 8; bottomPadding: 10
            columns: 3; spacing: 12
            readonly property real cell: (root.width - 28 - 24) / 3
            Repeater {
                model: root.themes.length ? [{ id: "", name: "Ararya (built in)", preview: "", size: 0, have: true }, ...root.themes] : []
                Item {
                    id: pic
                    required property var modelData
                    required property int index
                    readonly property bool on: modelData.id === root.now
                    readonly property bool busy: root.busy !== "" && root.busy === (modelData.id || "builtin")
                    Enter { of: pic; order: pic.index; dy: 26; zoom: 0.9; tilt: -30 }
                    width: grid.cell; height: width * 9 / 16 + 26
                    ClippingRectangle {
                        id: shot
                        width: parent.width; height: width * 9 / 16
                        radius: pic.on ? 24 : 14; color: Theme.surface
                        Behavior on radius { Anim { type: Anim.FastSpatial } }
                        Icon { anchors.centerIn: parent; text: "lock"; size: 34; color: Theme.dim }
                        Image {
                            anchors.fill: parent; source: pic.modelData.preview ? "file://" + pic.modelData.preview : ""
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                            scale: touch.containsMouse ? 1.07 : 1
                            Behavior on scale { Anim {} }
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { Anim { type: Anim.Effects } }
                        }
                        // a bar runs along the bottom while the theme is downloading
                        Rectangle { visible: pic.busy; anchors.fill: parent; color: "black"; opacity: 0.5 }
                        Rectangle {
                            id: bar
                            visible: pic.busy
                            y: parent.height - 4; height: 4; radius: 2; width: parent.width * 0.4; color: Theme.accent
                            SequentialAnimation on x { running: pic.busy; loops: Animation.Infinite
                                NumberAnimation { from: -bar.width; to: shot.width; duration: 1100; easing.type: Easing.InOutQuad } }
                        }
                    }
                    Rectangle { anchors.fill: shot; radius: shot.radius; color: "transparent"; border { width: pic.on ? 3 : 0; color: Theme.accent } }
                    Label { y: shot.height + 6; x: 4; width: parent.width - 70; elide: Text.ElideRight; text: pic.modelData.name; bold: pic.on; color: pic.on ? Theme.accent : Theme.text; font.pixelSize: Theme.px(12) }
                    Label { y: shot.height + 6; anchors { right: parent.right; rightMargin: 4 } text: pic.busy ? "Getting it" : pic.modelData.have ? "" : (pic.modelData.size / 1e6 < 1 ? "<1 MB" : Math.round(pic.modelData.size / 1e6) + " MB"); color: Theme.dim; font.pixelSize: Theme.px(12) }
                    MouseArea { id: touch; readonly property bool navStop: true; readonly property int navRadius: shot.radius; function press() { clicked(null); } anchors.fill: shot; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!pic.on) root.run("use", pic.modelData.id) }
                }
            }
        }
        Label { leftPadding: 18; bottomPadding: 10; width: root.width - 18; wrapMode: Text.WordWrap; text: "Themes by Darkkal44, GPL-3.0. A theme is downloaded when you pick it."; color: Theme.dim; font.pixelSize: Theme.px(12) }
    }
}
