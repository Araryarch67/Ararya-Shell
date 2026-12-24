import QtQuick
import qs.config
import qs.components
import qs.services

// The animation tree and its curves
Column {
    id: root
    spacing: 18
    property string open: ""
    property string shaping: ""
    readonly property var win: ["", "slide", "slide left", "slide right", "slide top", "slide bottom", "popin", "popin 80%", "gnomed"]
    readonly property var lay: ["", "slide", "slide left", "slide right", "slide top", "slide bottom", "popin", "popin 80%", "fade"]
    readonly property var work: ["", "slide", "slidevert", "fade", "slidefade", "slidefade 20%", "slidefadevert", "slidefadevert 15%"]
    readonly property var spin: ["", "once", "loop"]
    // [name, title, note, depth, parent, styles]
    readonly property var tree: [
        { name: "Windows", rows: [["windows", "Windows", "All window movement", 0, "global", win], ["windowsIn", "Opening", "", 1, "windows", win], ["windowsOut", "Closing", "", 1, "windows", win], ["windowsMove", "Moving", "Moving, dragging, resizing", 1, "windows", win]] },
        { name: "Workspaces", rows: [["workspaces", "Workspaces", "Switching workspaces", 0, "global", work], ["workspacesIn", "Coming in", "", 1, "workspaces", work], ["workspacesOut", "Going out", "", 1, "workspaces", work],
            ["specialWorkspace", "Scratchpad", "", 1, "workspaces", work], ["specialWorkspaceIn", "Scratchpad opening", "", 2, "specialWorkspace", work], ["specialWorkspaceOut", "Scratchpad closing", "", 2, "specialWorkspace", work]] },
        { name: "Layers", rows: [["layers", "Layers", "Bars, launchers and other shell parts", 0, "global", lay], ["layersIn", "Opening", "", 1, "layers", lay], ["layersOut", "Closing", "", 1, "layers", lay]] },
        { name: "Fades", rows: [["fade", "Fade", "All fades", 0, "global", []], ["fadeIn", "Window opening", "", 1, "fade", []], ["fadeOut", "Window closing", "", 1, "fade", []], ["fadeSwitch", "Changing focus", "Opacity of windows", 1, "fade", []], ["fadeShadow", "Shadow", "", 1, "fade", []], ["fadeGlow", "Glow", "", 1, "fade", []], ["fadeDim", "Dimming", "", 1, "fade", []],
            ["fadeLayers", "Layers", "", 1, "fade", []], ["fadeLayersIn", "Layer opening", "", 2, "fadeLayers", []], ["fadeLayersOut", "Layer closing", "", 2, "fadeLayers", []], ["fadePopups", "Pop-ups", "", 1, "fade", []], ["fadePopupsIn", "Pop-up opening", "", 2, "fadePopups", []], ["fadePopupsOut", "Pop-up closing", "", 2, "fadePopups", []], ["fadeDpms", "Screen on and off", "", 1, "fade", []]] },
        { name: "Other", rows: [["global", "Everything", "Used by every animation that is not set", 0, "", []], ["border", "Border color", "", 1, "global", []], ["borderangle", "Border gradient angle", "Loop keeps the GPU busy all the time", 1, "global", spin], ["shadowangle", "Shadow gradient angle", "Loop keeps the GPU busy all the time", 1, "global", spin], ["glowangle", "Glow gradient angle", "Loop keeps the GPU busy all the time", 1, "global", spin], ["zoomFactor", "Cursor zoom", "", 1, "global", []], ["monitorAdded", "New monitor", "", 1, "global", []]] }
    ]
    readonly property var names: ["default", ...Object.keys(Hypr.curves).filter(n => n !== "default")]
    // what a leaf really uses, and where it comes from
    function used(name) {
        let n = name, l = Hypr.leaf(n);
        const all = [].concat(...tree.map(g => g.rows));
        while (l && !l.own) { n = all.find(r => r[0] === n)?.[4]; if (!n) break; l = Hypr.leaf(n); }
        return Object.assign({ enabled: true, speed: 8, curve: "default", style: "" }, l ?? {}, { from: n });
    }

    Repeater {
        model: root.tree
        Group {
            id: group
            required property var modelData
            title: modelData.name
            Repeater {
                model: group.modelData.rows
                Column {
                    id: row
                    required property var modelData
                    readonly property string leaf: modelData[0]
                    readonly property var now: Hypr.leaves.length > 0 ? root.used(leaf) : ({ enabled: true, speed: 1, curve: "default", style: "", from: leaf })
                    readonly property bool own: now.from === leaf
                    readonly property bool wide: root.open === leaf
                    function set(part) { Hypr.setLeaf(leaf, Object.assign({ enabled: now.enabled, speed: now.speed, curve: now.curve, style: now.style }, part)); }
                    width: parent.width
                    Item {
                        width: row.width; height: line.height
                        SetRow {
                            id: line
                            x: row.modelData[3] * 18; width: parent.width - x
                            title: row.modelData[1]
                            note: (row.modelData[2] ? row.modelData[2] + "\n" : "") + (!row.own ? "Same as " + (group.modelData.rows.find(r => r[0] === row.now.from)?.[1] ?? "Everything").toLowerCase()
                                : !row.now.enabled ? "Off" : `${Math.round(row.now.speed * 100)} ms, ${row.now.curve}${row.now.style ? ", " + row.now.style : ""}`)
                            IconButton { visible: !!Hypr.leaf(row.leaf)?.edited; icon: "undo"; size: 17; tone: Theme.variant; onClicked: Hypr.resetLeaf(row.leaf) }
                            IconButton { icon: row.wide ? "expand_less" : "tune"; size: 18; tone: Theme.variant; onClicked: root.open = row.wide ? "" : row.leaf }
                            Toggle { anchors.verticalCenter: parent.verticalCenter; on: row.now.enabled; onToggled: row.set({ enabled: !on }) }
                        }
                    }
                    Loader {
                        active: row.wide; visible: active
                        width: row.width
                        sourceComponent: Column {
                            HyprControl { title: "Duration"; note: "In tenths of a second"; type: "float"; min: 0.1; max: 20; value: row.now.speed; onPut: v => row.set({ speed: v }) }
                            HyprControl { title: "Curve"; type: "choice"; options: root.names.map(n => ({ name: n, value: n })); value: row.now.curve; onPut: v => row.set({ curve: v }) }
                            HyprControl { visible: row.modelData[5].length > 0; title: "Style"; note: "A percentage or a side can be added"; type: "string"; value: row.now.style; options: row.modelData[5].map(s => ({ name: s || "Default", value: s })); onPut: v => row.set({ style: v }) }
                        }
                    }
                    Label { visible: text !== ""; leftPadding: 18; bottomPadding: 10; width: row.width; wrapMode: Text.WordWrap; text: Hypr.errors["leaf " + row.leaf] ?? ""; color: Theme.critical; font.pixelSize: Theme.px(12) }
                }
            }
        }
    }

    Group {
        title: "Curves"
        Repeater {
            model: Object.keys(Hypr.curves)
            Column {
                id: curve
                required property string modelData
                readonly property var c: Hypr.curves[modelData] ?? { spec: null, base: true }
                readonly property bool spring: c.spec?.type === "spring"
                readonly property bool wide: root.shaping === modelData
                function point(i, j, v) { const p = c.spec.points.map(q => [...q]); p[i][j] = v; Hypr.setCurve(modelData, { type: "bezier", points: p }); }
                function spec(part) { Hypr.setCurve(modelData, Object.assign({ type: "spring", mass: 1, stiffness: 100, damping: 15 }, c.spec, part)); }
                width: parent.width
                SetRow {
                    height: 80
                    title: curve.modelData
                    note: !curve.c.spec ? "" : curve.spring ? `Spring: mass ${Hypr.show("float", curve.c.spec.mass)}, stiffness ${Hypr.show("float", curve.c.spec.stiffness)}, damping ${Hypr.show("float", curve.c.spec.damping)}` : "Bezier: " + Array.from(curve.c.spec.points).map(p => Array.from(p).join(", ")).join("  \u2192  ")
                    IconButton { visible: curve.c.edited === true; anchors.verticalCenter: parent.verticalCenter; icon: curve.c.base ? "undo" : "delete"; size: 17; tone: Theme.variant; onClicked: Hypr.removeCurve(curve.modelData) }
                    IconButton { anchors.verticalCenter: parent.verticalCenter; icon: curve.wide ? "expand_less" : "tune"; size: 18; tone: Theme.variant; onClicked: root.shaping = curve.wide ? "" : curve.modelData }
                    Curve { anchors.verticalCenter: parent.verticalCenter; spec: curve.c.spec }
                }
                Loader {
                    active: curve.wide && !curve.spring && !!curve.c.spec; visible: active; width: curve.width
                    sourceComponent: Column {
                        HyprControl { title: "First point, across"; type: "float"; min: 0; max: 1; value: curve.c.spec.points[0][0]; onPut: v => curve.point(0, 0, v) }
                        HyprControl { title: "First point, up"; type: "float"; min: -1; max: 2; value: curve.c.spec.points[0][1]; onPut: v => curve.point(0, 1, v) }
                        HyprControl { title: "Second point, across"; type: "float"; min: 0; max: 1; value: curve.c.spec.points[1][0]; onPut: v => curve.point(1, 0, v) }
                        HyprControl { title: "Second point, up"; type: "float"; min: -1; max: 2; value: curve.c.spec.points[1][1]; onPut: v => curve.point(1, 1, v) }
                    }
                }
                Loader {
                    active: curve.wide && curve.spring; visible: active; width: curve.width
                    sourceComponent: Column {
                        HyprControl { title: "Mass"; note: "Best left at 1"; type: "float"; min: 0.1; max: 10; value: curve.c.spec.mass; onPut: v => curve.spec({ mass: v }) }
                        HyprControl { title: "Stiffness"; note: "Higher is faster"; type: "float"; min: 1; max: 1000; value: curve.c.spec.stiffness; onPut: v => curve.spec({ stiffness: v }) }
                        HyprControl { title: "Damping"; note: "Lower bounces more"; type: "float"; min: 0.1; max: 100; value: curve.c.spec.damping; onPut: v => curve.spec({ damping: v }) }
                    }
                }
                Label { visible: text !== ""; leftPadding: 18; bottomPadding: 10; width: curve.width; wrapMode: Text.WordWrap; text: Hypr.errors["curve " + curve.modelData] ?? ""; color: Theme.critical; font.pixelSize: Theme.px(12) }
            }
        }
        SetRow {
            title: "New curve"
            note: /^\w*$/.test(fresh.text) ? "" : "Only letters, numbers and _"
            Field { id: fresh; width: 150; hint: "Name" }
            Btn { word: "Bezier"; onClicked: make({ type: "bezier", points: [[0.2, 0], [0, 1]] }) }
            Btn { word: "Spring"; onClicked: make({ type: "spring", mass: 1, stiffness: 200, damping: 20 }) }
            function make(spec) { const n = fresh.text.trim(); if (!/^\w+$/.test(n) || Hypr.curves[n]) return; Hypr.setCurve(n, spec); root.shaping = n; fresh.text = ""; }
        }
    }
}
