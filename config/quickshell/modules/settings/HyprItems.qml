import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Rules, gestures, devices, variables, startup apps, permissions, custom shortcuts
Column {
    id: root
    property string kind
    readonly property var info: Hypr.kinds[kind]
    readonly property var list: Hypr.items(kind)
    property var editing: null      // the item, or { kind, index: undefined } for a new one
    property var draft: ({})
    property string problem
    property bool busy: false
    onKindChanged: editing = null
    spacing: 18

    function begin(item) { problem = ""; draft = JSON.parse(JSON.stringify(item.spec)); editing = item; }
    function keep() {
        busy = true;
        // empty boxes are the same as not set
        const clean = o => Hypr.pairs(Object.entries(o).filter(([, v]) => v !== "" && v !== undefined).map(([k, v]) => [k, v && typeof v === "object" && v.length === undefined ? clean(v) : v]));
        const spec = clean(draft);
        if (root.kind === "env") spec.value = draft.value ?? "";
        Hypr.store(editing, spec, err => { root.busy = false; root.problem = err; if (!err) root.editing = null; });
    }
    function head(s) {
        const m = s.match ?? {};
        if (kind === "window_rules") return s.name || Object.entries(m).map(([k, v]) => `${k.replace(/_/g, " ")}: ${v}`).join(", ") || "Every window";
        if (kind === "layer_rules") return s.name || m.namespace || "Every layer";
        if (kind === "workspace_rules") return "Workspace " + s.workspace;
        if (kind === "binds") return s.description || s.command || s.action;
        if (kind === "gestures") return `${s.fingers} fingers, ${s.direction}`;
        if (kind === "autostart") return s.cmd;
        if (kind === "permissions") return s.binary;
        return s.name;
    }
    function body(s) {
        if (kind === "binds") return s.keys;
        if (kind === "env") return s.value;
        if (kind === "gestures") return (s.mods ? s.mods + ": " : "") + (s.action === "<function>" ? "Lua function in hyprland.lua" : s.action);
        if (kind === "autostart") return ({ start: "At login", reload: "On every config reload", shutdown: "At logout" })[s.when];
        if (kind === "permissions") return `${s.type}: ${s.mode}`;
        return Object.entries(s).filter(([k]) => !["match", "name", "workspace", "enabled"].includes(k) || (k === "workspace" && kind === "window_rules"))
            .map(([k, v]) => v === true ? k.replace(/_/g, " ") : v === false ? `${k.replace(/_/g, " ")} off` : `${k.replace(/_/g, " ")} ${k.includes("color") && v.colors ? v.colors.map(Hypr.hex).join(" ") : Hypr.show(k.startsWith("gaps") || k.endsWith("gaps") ? "gaps" : Array.isArray(v) || v.length !== undefined && typeof v === "object" ? "vec" : typeof v === "object" ? "map" : "string", v)}`).join(", ");
    }

    Column {
        visible: !root.editing
        width: root.width
        spacing: 18
        Row {
            width: parent.width
            spacing: 14
            Btn { id: plus; main: true; icon: "add"; word: "New " + root.info.one; onClicked: root.begin({ kind: root.kind, index: undefined, base: false, spec: root.info.base }) }
            Label { width: parent.width - plus.width - 14; anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; wrapMode: Text.WordWrap; text: root.info.later ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Group {
            visible: root.list.length > 0
            Repeater {
                model: root.list
                SetRow {
                    id: row
                    required property var modelData
                    readonly property var it: modelData
                    readonly property bool locked: it.kind === "gestures" && it.spec.action === "<function>"
                    opacity: it.off ? 0.5 : 1
                    title: root.head(it.spec) ?? ""
                    note: [root.body(it.spec), it.off ? "Off" : it.base ? (it.edited ? "Changed from hyprland.lua" : "") : "Added here"].filter(s => s).join("\n")
                    IconButton { visible: !row.it.base && row.it.index > 0 && ["window_rules", "layer_rules"].includes(root.kind); icon: "arrow_upward"; size: 17; tone: Theme.variant; onClicked: Hypr.raise(row.it) }
                    IconButton { visible: row.it.edited || !row.it.base; icon: row.it.base ? "undo" : "delete"; size: 17; tone: Theme.variant; onClicked: Hypr.remove(row.it) }
                    IconButton { visible: !row.locked; icon: "edit"; size: 17; tone: Theme.variant; onClicked: root.begin(row.it) }
                    Toggle { anchors.verticalCenter: parent.verticalCenter; on: !row.it.off; onToggled: Hypr.toggle(row.it) }
                }
            }
        }
        Label { visible: root.list.length === 0; leftPadding: 18; text: `No ${root.info.one} yet.`; color: Theme.dim }
    }

    Column {
        visible: !!root.editing
        width: root.width
        spacing: 14
        HyprForm { width: parent.width; groups: root.editing ? root.info.groups : []; value: root.draft; onPut: v => root.draft = v }
        Label { visible: text !== ""; leftPadding: 18; width: parent.width; wrapMode: Text.WordWrap; text: root.problem; color: Theme.critical }
        Row {
            anchors.right: parent.right
            spacing: 10
            Btn { word: "Cancel"; onClicked: root.editing = null }
            // taking the focus makes a box that is still being typed in accept its text
            Btn { id: done; main: true; word: root.busy ? "Checking" : "Save"; onClicked: { done.forceActiveFocus(); if (!root.busy) Qt.callLater(root.keep); } }
        }
    }
}
