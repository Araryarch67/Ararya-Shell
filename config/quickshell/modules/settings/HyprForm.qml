import QtQuick
import qs.config
import qs.components
import qs.services

// Edits an object by schema: fields in use are rows, the rest wait under "Add"
Column {
    id: root
    property var groups: []        // [{ title, at, fields: [[key, type, note, choices]] }]
    property var value: ({})
    signal put(var v)
    spacing: 14

    function get(g, key) { return g.at ? value[g.at]?.[key] : value[key]; }
    function set(g, key, v) {
        const next = Object.assign({}, value), into = g.at ? Object.assign({}, next[g.at]) : next;
        if (v === undefined) delete into[key]; else into[key] = v;
        if (g.at) next[g.at] = into;
        put(next);
    }
    function first(f) { return ({ bool: true, int: 0, float: 1, gaps: { top: 0, right: 0, bottom: 0, left: 0 }, vec: [0, 0], gradient: { colors: ["rgba(ffffffff)"], angle: 0 }, map: {} })[f[1]] ?? (["enum", "choice"].includes(f[1]) ? f[3][0].value : ""); }
    function name(key) { const t = key.replace(/_/g, " "); return t.charAt(0).toUpperCase() + t.slice(1); }

    Repeater {
        model: root.groups
        Group {
            id: group
            required property var modelData
            property bool more: false
            readonly property var used: modelData.fields.filter(f => root.get(modelData, f[0]) !== undefined)
            readonly property var rest: modelData.fields.filter(f => root.get(modelData, f[0]) === undefined)
            title: modelData.title
            width: root.width
            Repeater {
                model: group.used.map(f => f[0])       // rows survive a new value
                HyprControl {
                    id: row
                    required property string modelData
                    readonly property var f: group.modelData.fields.find(x => x[0] === modelData)
                    readonly property var v: root.get(group.modelData, modelData)
                    title: root.name(modelData)
                    note: f[2]
                    type: f[1]
                    value: f[1] === "string" ? Hypr.show("string", v) : f[1] === "gradient" && typeof v === "string" ? ({ colors: v.split(/\s+(?=rgb|#|0x)/), angle: 0 }) : f[1] === "gaps" && typeof v === "number" ? ({ top: v, right: v, bottom: v, left: v }) : v
                    options: f[3] === "devices" ? Hypr.devices.map(d => ({ name: d, value: d })) : f[3] ?? []
                    changed: true; undoIcon: "close"
                    onPut: v => root.set(group.modelData, modelData, v)
                    onUndo: root.set(group.modelData, modelData, undefined)
                }
            }
            Item {
                visible: group.rest.length > 0
                width: parent.width; height: pool.y + (pool.visible ? pool.height + 12 : 0)
                Btn { id: opener; x: 18; y: 8; icon: group.more ? "expand_less" : "add"; word: group.more ? "Less" : "Add"; onClicked: group.more = !group.more }
                Flow {
                    id: pool
                    visible: group.more
                    x: 18; y: opener.y + opener.height + 10
                    width: parent.width - 36
                    spacing: 8
                    Repeater {
                        model: group.more ? group.rest : []
                        Rectangle {
                            id: chip
                            required property var modelData
                            width: word.implicitWidth + 24; height: 30; radius: 15
                            color: Theme.surface
                            Label { id: word; anchors.centerIn: parent; text: root.name(chip.modelData[0]); color: Theme.variant; font.pixelSize: Theme.px(12) }
                            StateLayer { id: over; onClicked: root.set(group.modelData, chip.modelData[0], root.first(chip.modelData)) }
                        }
                    }
                }
            }
        }
    }
}
