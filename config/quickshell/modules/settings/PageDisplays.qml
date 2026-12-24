import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.displays

Column {
    id: root
    spacing: 18
    Component.onCompleted: Displays.refresh()

    // unconfirmed changes
    Rectangle {
        visible: Displays.left > 0
        width: root.width; height: 60; radius: 20
        color: Theme.selected
        Label { x: 18; anchors.verticalCenter: parent.verticalCenter; text: `Keep this setting? Going back in ${Displays.left} s`; color: Theme.selectedText }
        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 8
            component Btn: Rectangle {
                property string word
                property bool main: false
                signal clicked()
                width: w.implicitWidth + 30; height: 34; radius: 17
                color: main ? Theme.accent : Theme.card
                Label { id: w; anchors.centerIn: parent; text: parent.word; bold: parent.main; color: parent.main ? Theme.accentText : Theme.text }
                StateLayer { onClicked: parent.clicked() }
            }
            Btn { word: "Undo"; onClicked: Displays.undo() }
            Btn { word: "Keep"; main: true; onClicked: Displays.keep() }
        }
    }

    Group {
        title: "Mode"
        Row {
            x: 14; topPadding: 8; bottomPadding: 8; spacing: 10
            Repeater {
                model: Displays.modes
                ModeCard { width: (root.width - 28 - 30) / 4; onChosen: Displays.setMode(modelData.id) }
            }
        }
        Label {
            leftPadding: 18; bottomPadding: 10
            color: Theme.dim; font.pixelSize: Theme.px(12)
            text: Displays.second ? "Remembered for this monitor. SUPER + P opens this anywhere." : "Plug in a second screen to use the other modes."
        }
    }
    Repeater {
        model: Displays.list
        Group {
            id: mon
            required property var modelData
            property bool more: false
            readonly property var m: modelData
            readonly property string res: `${m.width}x${m.height}`
            readonly property var all: m.availableModes.map(s => /^(\d+x\d+)@([\d.]+)Hz$/.exec(s)).filter(x => x).map(x => ({ res: x[1], hz: x[2] }))
            readonly property bool turned: m.transform % 2 === 1
            title: Displays.label(m) + (m.disabled ? " (off)" : "") + (Displays.inside(m.name) ? "" : ", " + m.name)
            PickRow {
                visible: !mon.m.disabled && mon.all.length > 0
                title: "Resolution"
                value: mon.res
                options: [...new Set(mon.all.map(x => x.res))].slice(0, 12).map(r => ({ name: r.replace("x", " \u00d7 "), value: r }))
                onPicked: v => Displays.change(mon.m, { mode: v + "@" + mon.all.find(x => x.res === v).hz, scale: Displays.inside(mon.m.name) ? "auto" : 1 })
            }
            PickRow {
                visible: !mon.m.disabled && options.length > 1
                title: "Refresh rate"
                value: options.reduce((a, b) => a && Math.abs(a.value - mon.m.refreshRate) <= Math.abs(b.value - mon.m.refreshRate) ? a : b, null)?.value
                options: mon.all.filter(x => x.res === mon.res).map(x => ({ name: Math.round(Number(x.hz)) + " Hz", value: Number(x.hz) }))
                onPicked: v => Displays.change(mon.m, { mode: `${mon.res}@${v.toFixed(2)}` })
            }
            PickRow {
                visible: !mon.m.disabled
                title: "Scale"
                // only scales that divide the resolution evenly, others would look blurry
                options: [1, 1.2, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 2, 2.5, 3]
                    .filter(s => [mon.m.width, mon.m.height].every(v => Math.abs(v / s - Math.round(v / s)) < 0.001) && mon.m.width / s >= 960)
                    .map(s => ({ name: Math.round(s * 100) + "%", value: s }))
                value: options.find(o => Math.abs(o.value - mon.m.scale) < 0.01)?.value
                onPicked: v => Displays.change(mon.m, { scale: Number(v.toFixed(6)) })
            }
            PickRow {
                visible: !mon.m.disabled
                title: "Rotation"
                options: [{ name: "Normal", value: 0 }, { name: "90\u00b0", value: 1 }, { name: "180\u00b0", value: 2 }, { name: "270\u00b0", value: 3 }]
                value: mon.m.transform
                onPicked: v => Displays.change(mon.m, { transform: v })
            }
            PickRow {
                visible: !Displays.inside(mon.m.name) && Displays.mode === "extend"
                title: "Position, seen from the laptop"
                options: [{ name: "Left", value: "auto-left" }, { name: "Right", value: "auto-right" }, { name: "Above", value: "auto-up" }, { name: "Below", value: "auto-down" }]
                value: Displays.saved(mon.m).position ?? "auto-right"
                onPicked: v => Displays.change(mon.m, { position: v })
            }
            SetRow {
                visible: !mon.m.disabled
                title: "Advanced"; note: "Color, HDR, refresh rate, reserved space"
                IconButton { icon: mon.more ? "expand_less" : "tune"; size: 18; tone: Theme.variant; onClicked: mon.more = !mon.more }
            }
            Loader {
                active: mon.more && !mon.m.disabled; visible: active
                width: root.width
                sourceComponent: HyprForm {
                    groups: [{ title: "", fields: Hypr.monitorFields }]
                    value: Displays.saved(mon.m)
                    onPut: v => { const was = Displays.saved(mon.m), diff = {}; for (const f of Hypr.monitorFields) if (JSON.stringify(v[f[0]]) !== JSON.stringify(was[f[0]])) diff[f[0]] = v[f[0]]; Displays.change(mon.m, diff); }
                }
            }
            Label { visible: mon.m.disabled; leftPadding: 18; topPadding: 8; bottomPadding: 10; text: "Not used in this mode."; color: Theme.dim }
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
