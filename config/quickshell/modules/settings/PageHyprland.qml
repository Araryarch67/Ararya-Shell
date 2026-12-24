import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Everything Hyprland can be told, by category or by search
Column {
    id: root
    spacing: 18
    readonly property string at: Shell.hyprSection
    readonly property string query: find.text.trim().toLowerCase()
    readonly property var section: Hypr.sections.find(s => s.id === at) ?? null
    readonly property var kind: Hypr.kinds[at] ?? null
    property bool sure: false
    onAtChanged: { find.text = ""; step.dx = at === "" ? -60 : 60; step.go(); }
    Enter { id: step; of: root; when: false; dy: 0; zoom: 1 }
    readonly property var found: {
        if (query === "") return section ? Hypr.options.filter(o => section.from.includes(o.name.split(":")[0])) : [];
        const parts = query.split(/\s+/);
        return Hypr.options.filter(o => { const t = `${o.key} ${o.title} ${o.head} ${o.note}`.toLowerCase(); return parts.every(p => t.includes(p)); }).slice(0, 40);
    }
    readonly property var groups: {
        const map = new Map();
        for (const o of found) {
            const h = query === "" ? o.head : (Hypr.sections.find(s => s.from.includes(o.name.split(":")[0]))?.name ?? "") + ", " + o.head.toLowerCase();
            if (!map.has(h)) map.set(h, []);
            map.get(h).push(o.name);
        }
        return [...map].map(([name, rows]) => ({ name, rows }));
    }
    readonly property var byName: Hypr.pairs(Hypr.options.map(o => [o.name, o]))
    Component.onCompleted: Hypr.watched = true
    Component.onDestruction: { Hypr.watched = false; if (Hypr.left > 0) Hypr.undo(); }

    Rectangle {
        visible: Hypr.left > 0
        width: root.width; height: 60; radius: 20
        color: Theme.selected
        Label { x: 18; anchors.verticalCenter: parent.verticalCenter; text: `Keep this change? Going back in ${Hypr.left} s`; color: Theme.selectedText }
        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 8
            Btn { word: "Undo"; onClicked: Hypr.undo() }
            Btn { word: "Keep"; main: true; onClicked: Hypr.keep() }
        }
    }
    Rectangle {
        visible: Hypr.broken !== ""
        width: root.width; height: wrong.implicitHeight + 28; radius: 20
        color: Theme.card
        border { width: 1.5; color: Theme.critical }
        Label { id: wrong; x: 18; y: 14; width: parent.width - 36; wrapMode: Text.WordWrap; text: "Hyprland reports a problem in the config:\n" + Hypr.broken; color: Theme.critical; font.pixelSize: Theme.px(12) }
    }

    Row {
        width: root.width
        spacing: 10
        Rectangle {
            visible: root.at !== ""
            width: 42; height: 42; radius: 21
            color: Theme.card
            IconButton { anchors.centerIn: parent; icon: "arrow_back"; size: 20; onClicked: { find.text = ""; Shell.hyprSection = ""; } }
        }
        Rectangle {
            width: parent.width - (root.at !== "" ? 52 : 0); height: 42; radius: 21
            color: Theme.card
            Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 18; color: Theme.dim }
            Label { x: 46; anchors.verticalCenter: parent.verticalCenter; visible: find.text === ""; text: `Search ${Hypr.options.length || ""} Hyprland settings`; color: Theme.dim }
            TextInput {
                readonly property bool navStop: true
                id: find
                x: 46; width: parent.width - 64
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                font { family: Theme.textFont; pixelSize: Theme.px(13); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
            }
        }
    }

    component Entry: Row2 {
        required property var modelData
        x: 6; width: (parent?.width ?? 12) - 12; height: 54
        icon: modelData.icon; title: modelData.name; note: modelData.note; end: "chevron_right"
        onClicked: Shell.hyprSection = modelData.id
    }
    // start: categories
    Loader {
        width: root.width
        active: root.at === "" && root.query === ""; visible: active
        sourceComponent: Column {
            spacing: 18
            Group { title: "Settings"; Repeater { model: Hypr.sections; Entry {} } }
            Group { title: "Rules and lists"; Repeater { model: Object.entries(Hypr.kinds).map(([id, k]) => ({ id, name: k.name, icon: k.icon, note: k.note })); Entry {} } }
            Group {
                title: "Config file"
                SetRow { title: "hyprland.lua"; note: "Lua functions, events and submaps are written here"
                    Btn { icon: "edit"; word: "Open"; onClicked: Quickshell.execDetached(DefaultApps.terminal(["nvim", Hypr.folder + "/hyprland.lua"])) } }
                SetRow {
                    title: "Undo everything"; note: Hypr.count === 0 ? "Nothing on this page is changed" : `${Hypr.count} changed here. hyprland.lua itself is never touched`
                    Btn { visible: Hypr.count > 0; danger: root.sure; word: root.sure ? "Sure?" : "Reset"; onClicked: { if (root.sure) Hypr.resetAll(); root.sure = !root.sure; } }
                    Timer { running: root.sure; interval: 4000; onTriggered: root.sure = false }
                }
            }
        }
    }
    Label { visible: root.query === "" && root.at !== ""; leftPadding: 4; text: (root.section ?? root.kind)?.name ?? ""; bold: true; font.pixelSize: Theme.px(18) }

    Repeater {
        model: root.groups
        Group {
            id: group
            required property var modelData
            title: modelData.name
            Repeater {
                model: group.modelData.rows
                HyprControl {
                    required property string modelData
                    readonly property var o: root.byName[modelData]
                    title: o?.title ?? ""
                    note: !o ? "" : `${o.blocked || o.note}\n${o.key}${o.blocked ? "" : `, default ${o.usual === "" ? "empty" : o.usual}`}`
                    type: o?.type ?? ""
                    value: o?.value
                    options: o?.options ?? []
                    min: o?.min ?? null
                    max: o?.max ?? null
                    blocked: o?.blocked ?? ""
                    changed: !!o && Hypr.changed(o)
                    error: Hypr.errors[modelData] ?? ""
                    onPut: v => Hypr.set(o, v)
                    onUndo: Hypr.reset(o)
                }
            }
        }
    }
    Label { visible: root.query !== "" && root.found.length === 0; leftPadding: 18; text: "Nothing found."; color: Theme.dim }
    Loader { width: root.width; active: root.at === "animations" && root.query === ""; visible: active; sourceComponent: HyprAnimations {} }
    Loader { width: root.width; active: !!root.kind && root.query === ""; visible: active; sourceComponent: HyprItems { kind: root.at } }
}
