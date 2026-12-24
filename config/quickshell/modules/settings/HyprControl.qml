import QtQuick
import qs.config
import qs.components
import qs.services

// One Hyprland value of any type: bool, int, float, enum, choice, string, color, gradient, gaps, vec, map
Column {
    id: root
    property string title
    property string note
    property string type
    property var value
    property var options: []
    property var min: null
    property var max: null
    property string error
    property bool changed: false
    property string undoIcon: "undo"
    property string blocked
    signal put(var v)
    signal undo()
    width: parent?.width ?? 0

    readonly property bool paint: type === "color" || type === "gradient"
    readonly property bool ranged: (type === "int" || type === "float") && min !== null && max !== null && max - min <= 5000
    readonly property real step: type === "int" ? 1 : max - min <= 2 ? 0.01 : max - min <= 20 ? 0.1 : 1
    property bool open: false
    property string typo
    // show the new value at once, until Hyprland answers
    property var held
    readonly property var now: held !== undefined ? held : value
    Timer { id: settle; interval: 700; onTriggered: root.held = undefined }
    function send(v) { typo = ""; held = v; settle.restart(); put(v); }
    function typed(text) {
        const v = Hypr.parse(type, text);
        if (v === undefined) typo = ({ int: "Type a whole number.", float: "Type a number.", vec: "Type two numbers, such as 0 0.", gaps: "Type one number, or four: top right bottom left.", map: "Type name=value, separated by commas." })[type] ?? "Not valid.";
        else if (min !== null && v < min || max !== null && v > max) typo = `Between ${min} and ${max}.`;
        else send(v);
    }

    SetRow {
        title: root.title
        note: root.note
        IconButton { visible: root.changed; icon: root.undoIcon; size: 17; tone: Theme.variant; anchors.verticalCenter: parent.verticalCenter; onClicked: { root.held = undefined; root.typo = ""; root.undo(); } }
        Loader {
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: root.blocked ? null : root.type === "bool" ? flag : root.paint ? swatch : root.ranged ? range : ["enum", "choice"].includes(root.type) ? null : field
        }
    }
    Component { id: flag; Toggle { on: root.now === true; onToggled: root.send(!on) } }
    Component {
        id: field
        Field { width: ["int", "float"].includes(root.type) ? 90 : ["gaps", "vec"].includes(root.type) ? 130 : 230; value: Hypr.show(root.type, root.now); hint: root.type === "string" ? "Empty" : ""; wrong: root.typo !== ""; onAccepted: t => root.typed(t) }
    }
    Component {
        id: range
        Row {
            spacing: 10
            Slider {
                width: 150; anchors.verticalCenter: parent.verticalCenter
                value: (root.now - root.min) / (root.max - root.min)
                function go(v) { const n = Math.max(root.min, Math.min(root.max, Math.round(v / root.step) * root.step)); const c = Number(n.toFixed(4)); if (c !== root.now) root.send(c); }
                onMoved: v => go(root.min + v * (root.max - root.min))
                onScrolled: n => go(root.now + n * root.step)
            }
            Field { width: 74; value: Hypr.show(root.type, root.now); wrong: root.typo !== ""; onAccepted: t => root.typed(t) }
        }
    }
    Component {
        id: swatch
        Row {
            spacing: 10
            Rectangle {
                width: 54; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                border { width: 1; color: Theme.line }
                readonly property var list: root.type === "color" ? [root.now] : (root.now?.colors ?? [root.now])
                color: list[0] ? Hypr.qt(list[0]) : "transparent"
                Rectangle { visible: parent.list.length > 1; x: parent.width / 2; width: parent.width / 2; height: parent.height; topRightRadius: 15; bottomRightRadius: 15; color: Hypr.qt(parent.list[parent.list.length - 1]) }
                StateLayer { onClicked: root.open = !root.open }
            }
            Field {
                width: 110; visible: root.type === "color" || (root.now?.colors ?? []).length <= 1
                value: Hypr.hex(root.type === "color" ? root.now : root.now?.colors?.[0] ?? root.now)
                wrong: root.typo !== ""
                hint: "Not set"
                onAccepted: t => {
                    if (!/^#?([0-9a-f]{6}|[0-9a-f]{8})$/i.test(t.trim())) { root.typo = "Type a color such as #33ccff."; return; }
                    const c = Hypr.pack(Hypr.qt(t.trim()));
                    root.send(root.type === "color" ? c : { colors: [c], angle: root.now?.angle ?? 0 });
                }
            }
        }
    }
    Loader { width: root.width; active: root.paint && root.open; visible: active; sourceComponent: ColorEdit { gradient: root.type === "gradient"; value: root.now; onPut: v => root.send(v) } }
    Chips {
        visible: root.options.length > 0 && !root.blocked
        x: 18; width: root.width - 36
        bottomPadding: 12
        options: root.options
        value: root.now
        onPicked: v => root.send(v)
    }
    Label { visible: text !== ""; leftPadding: 18; rightPadding: 18; bottomPadding: 12; width: root.width; wrapMode: Text.WordWrap; text: root.typo || root.error; color: Theme.critical; font.pixelSize: Theme.px(12) }
}
