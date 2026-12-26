import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.displays

Column {
    id: root
    spacing: 18
    Component.onCompleted: Displays.refresh()

    Group {
        title: "Mode"
        Grid {
            columns: Displays.drawn.length > 5 ? 2 : 4
            x: 14; topPadding: 8; bottomPadding: 8; spacing: 10
            Repeater {
                model: Displays.modes
                ModeCard { width: many ? (root.width - 28 - 10) / 2 : (root.width - 28 - 30) / 4; onChosen: Displays.setMode(modelData.id) }
            }
        }
        Label {
            leftPadding: 18; bottomPadding: 10
            color: Theme.dim; font.pixelSize: Theme.px(12)
            text: Displays.second ? "Remembered for " + (Displays.others.length > 1 ? "these monitors together" : "this monitor") + ". SUPER + P opens this anywhere." : "Plug in a second screen to use the other modes."
        }
    }
    ScreenMap { width: root.width; chosen: root.m?.name ?? ""; onPicked: name => root.at = name }
    Flow {
        visible: Displays.list.length > 1
        width: root.width; spacing: 8
        Repeater {
            model: [...Displays.list].sort((a, b) => Displays.number(a) - Displays.number(b)).map(m => m.name)
            Rectangle {
                id: tab
                required property string modelData
                readonly property var m: Displays.list.find(x => x.name === modelData) ?? null
                readonly property bool on: root.m?.name === modelData
                width: tabLine.implicitWidth + 32; height: 38; radius: on ? 19 : 12; color: on ? Theme.selected : Theme.card
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                Behavior on color { CAnim {} }
                Row {
                    id: tabLine; anchors.centerIn: parent; spacing: 8
                    Label { text: tab.m ? Displays.number(tab.m) : ""; bold: true; color: tab.on ? Theme.selectedText : Theme.accent }
                    Label { text: (tab.m ? (Displays.list.length > 5 && tab.m.model && !Displays.builtin(tab.m.name) ? tab.m.model : Displays.label(tab.m)) : "") + (tab.m?.disabled ? " (off)" : ""); color: tab.on ? Theme.selectedText : Theme.variant }
                }
                StateLayer { onClicked: root.at = tab.modelData }
            }
        }
    }
    Loader { active: root.m !== null; visible: active; width: root.width; sourceComponent: one }
    property string at: ""
    readonly property var m: Displays.list.find(x => x.name === at) ?? Displays.list.find(x => x.focused) ?? Displays.list[0] ?? null
    Component {
        id: one
        Group {
            id: mon
            property bool more: false
            readonly property var m: root.m ?? ({ name: "", availableModes: [], transform: 0, disabled: true })
            readonly property bool used: !m.disabled && (m.mirrorOf ?? "none") === "none"
            readonly property var mine: Displays.saved(m)
            readonly property string res: `${m.width}x${m.height}`
            readonly property var all: m.availableModes.map(s => /^(\d+x\d+)@([\d.]+)Hz$/.exec(s)).filter(x => x).map(x => ({ res: x[1], hz: x[2] }))
            readonly property real good: used ? Displays.bestScale(m) : 1
            readonly property bool hdr: mine.cm === "hdr" || mine.cm === "hdredid"
            title: Displays.label(m)
            SetRow {
                visible: mon.used
                title: [mon.m.model, mon.m.physicalWidth > 60 ? (Math.sqrt(mon.m.physicalWidth ** 2 + mon.m.physicalHeight ** 2) / 25.4).toFixed(1) + " inch" : ""].filter(x => x).join(", ") || mon.m.name
                note: `Plug ${mon.m.name}. Now ${mon.m.width} \u00d7 ${mon.m.height} at ${Math.round(mon.m.refreshRate)} Hz, everything drawn as on ${Math.round(mon.m.width / mon.m.scale)} \u00d7 ${Math.round(mon.m.height / mon.m.scale)}`
                Btn {
                    visible: Object.keys(mon.mine).length > 0
                    icon: "restart_alt"; word: "Defaults"
                    onClicked: Displays.forget(mon.m)
                }
            }
            SetRow {
                visible: !Displays.inside(mon.m.name) && Displays.others.length > 1 && (Displays.mode === "extend" || Displays.mode === "external")
                title: "Use this screen"
                Toggle { on: !mon.m.disabled; onToggled: if (mon.m.disabled || Displays.live.length > 1) Displays.change(mon.m, { off: mon.m.disabled ? undefined : true }) }
            }
            PickRow {
                visible: mon.used && mon.all.length > 0
                title: "Resolution"
                value: mon.res
                options: [...new Set(mon.all.map(x => x.res))].slice(0, 12).map((r, i) => ({ name: r.replace("x", " \u00d7 ") + (i ? "" : ", sharpest"), value: r }))
                onPicked: v => Displays.change(mon.m, { mode: v + "@" + mon.all.find(x => x.res === v).hz, scale: Displays.inside(mon.m.name) ? "auto" : 1 })
            }
            PickRow {
                visible: mon.used && options.length > 1
                title: "Refresh rate"
                value: options.reduce((a, b) => a && Math.abs(a.value - mon.m.refreshRate) <= Math.abs(b.value - mon.m.refreshRate) ? a : b, null)?.value
                options: mon.all.filter(x => x.res === mon.res).map(x => ({ name: Number(x.hz).toFixed(2).replace(/\.?0+$/, "") + " Hz", value: Number(x.hz) }))
                onPicked: v => Displays.change(mon.m, { mode: `${mon.res}@${v.toFixed(2)}` })
            }
            PickRow {
                visible: mon.used
                title: "Scale, how big everything is"
                options: Displays.scales(mon.m).map(s => ({ name: Math.round(s * 100) + "%" + (Math.abs(s - mon.good) < 0.001 ? ", recommended" : ""), value: s }))
                value: options.find(o => Math.abs(o.value - mon.m.scale) < 0.01)?.value
                onPicked: v => Displays.change(mon.m, { scale: Number(v.toFixed(6)) })
            }
            PickRow {
                visible: mon.used
                title: "Rotation"
                options: [{ name: "Normal", value: 0 }, { name: "90\u00b0", value: 1 }, { name: "180\u00b0", value: 2 }, { name: "270\u00b0", value: 3 }]
                value: mon.m.transform
                onPicked: v => Displays.change(mon.m, { transform: v })
            }
            SetRow {
                visible: mon.used
                readonly property bool can: mon.m.hardwareDetails?.vrrCapable ?? false
                title: "Variable refresh rate"
                note: can ? "The screen follows the speed of the game, without tearing" : "This screen does not support it"
                Chips { visible: parent.parent.can; width: 260; value: mon.mine.vrr ?? 0; options: [{ name: "Off", value: 0 }, { name: "Fullscreen", value: 2 }, { name: "Always", value: 1 }]; onPicked: v => Displays.change(mon.m, { vrr: v }) }
            }
            SetRow {
                visible: mon.used
                readonly property bool can: mon.m.hardwareDetails?.hdr ?? false
                title: "HDR"
                note: can ? "Brighter highlights and more colors, in 10 bit" : "This screen does not support it"
                Toggle { visible: parent.parent.can; on: mon.hdr; onToggled: Displays.change(mon.m, mon.hdr ? { cm: undefined, bitdepth: undefined, sdr_max_luminance: undefined, sdrbrightness: undefined } : { cm: "hdr", bitdepth: 10, sdr_max_luminance: Displays.builtin(mon.m.name) ? 400 : 203, sdrbrightness: undefined }) }
            }
            PickRow {
                visible: mon.used && mon.hdr
                title: "Brightness of normal apps in HDR"
                options: [{ name: "Dim room, 120 nits", value: 120 }, { name: "Standard, 203 nits", value: 203 }, { name: "Bright, 300 nits", value: 300 }, { name: "Brighter, 400 nits", value: 400 }, { name: "Brightest, 500 nits", value: 500 }]
                value: mon.mine.sdr_max_luminance ?? 80
                onPicked: v => Displays.change(mon.m, { sdr_max_luminance: v, sdrbrightness: undefined })
            }
            SetRow {
                visible: mon.used && mon.hdr && Displays.builtin(mon.m.name)
                title: "The brightness keys do little in HDR"; note: "Many laptop screens set their own light then, so choose it above"
            }
            SetRow {
                visible: mon.used
                title: "Advanced"; note: "Color preset and profile, brightness curve, reserved space"
                IconButton { icon: mon.more ? "expand_less" : "tune"; size: 18; tone: Theme.variant; onClicked: mon.more = !mon.more }
            }
            Loader {
                active: mon.more && mon.used; visible: active
                width: root.width
                sourceComponent: HyprForm {
                    groups: [{ title: "", fields: Hypr.monitorFields }]
                    value: mon.mine
                    onPut: v => { const was = mon.mine, diff = {}; for (const f of Hypr.monitorFields) if (JSON.stringify(v[f[0]]) !== JSON.stringify(was[f[0]])) diff[f[0]] = v[f[0]]; Displays.change(mon.m, diff); }
                }
            }
            Label { visible: !mon.used; leftPadding: 18; topPadding: 8; bottomPadding: 10; text: mon.m.disabled ? "Not used in this mode." : "Shows the same as the first screen."; color: Theme.dim }
        }
    }
    Group {
        title: "Night light"
        SetRow { title: "Night light"; note: Night.missing ? "The package hyprsunset is missing" : "Warmer colors, easier on the eyes"; Toggle { on: Night.on; onToggled: Night.toggle() } }
        SetSlider { title: "Warmth"; key: "nightTemp"; from: 2500; to: 6000; step: 100; show: v => v + " K" }
        SetToggle { title: "Every night"; note: "Turns on and off by itself"; key: "nightAuto" }
        SetSlider { visible: Config.s.nightAuto; title: "From"; key: "nightFrom"; from: 15; to: 23.5; step: 0.5; show: v => Night.time(v) }
        SetSlider { visible: Config.s.nightAuto; title: "Until"; key: "nightTo"; from: 3; to: 11; step: 0.5; show: v => Night.time(v) }
    }
}
