import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config
import qs.components
import qs.services

Column {
    id: root
    spacing: 18
    property var bat: ({})
    property string bad: ""
    readonly property string at: bat.at ?? ""
    readonly property var mins: [{ name: "Never", value: 0 }, { name: "2 min", value: 2 }, { name: "5 min", value: 5 }, { name: "10 min", value: 10 }, { name: "15 min", value: 15 }, { name: "30 min", value: 30 }, { name: "1 hour", value: 60 }]
    function span(s) { const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return h > 0 ? `${h} h ${m} min` : `${m} min`; }
    Process {
        id: ask
        running: true
        command: ["sh", "-c", `p=$(upower -e | grep -m1 battery_BAT) || exit; echo "at $p"; for k in EnergyFull EnergyFullDesign EnergyRate Capacity ChargeCycles ChargeEndThreshold ChargeStartThreshold ChargeThresholdEnabled ChargeThresholdSupported; do echo "$k $(busctl get-property org.freedesktop.UPower "$p" org.freedesktop.UPower.Device $k 2>/dev/null | cut -d' ' -f2-)"; done`]
        stdout: StdioCollector { onStreamFinished: { const o = {}; for (const l of text.trim().split("\n")) { const i = l.indexOf(" "); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1); } root.bat = o; } }
    }
    Timer { running: true; repeat: true; interval: 5000; onTriggered: ask.running = true }
    Process { id: limit; stderr: StdioCollector { id: why } onExited: code => { root.bad = code ? "The battery did not take it" : ""; ask.running = true; } }

    Rectangle {
        visible: Sys.hasBattery
        width: root.width; height: 116; radius: 28; color: Theme.selected
        Battery { id: big; x: 26; width: 100; height: 52; anchors.verticalCenter: parent.verticalCenter }
        Column {
            anchors { left: big.right; leftMargin: 24; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 2
            Label { text: Sys.battery + "%"; bold: true; font.pixelSize: Theme.px(30); color: Theme.selectedText }
            Label { color: Theme.selectedText; text: { const d = Sys.dev; const w = Number(root.bat.EnergyRate ?? 0); return (Sys.plugged ? (d?.timeToFull > 0 ? "Full in " + root.span(d.timeToFull) : "Plugged in") : (d?.timeToEmpty > 0 ? root.span(d.timeToEmpty) + " left" : "On battery")) + (w > 0.5 ? `, ${w.toFixed(1)} W` : ""); } }
        }
    }
    Group {
        title: "Power mode"
        Row {
            x: 14; topPadding: 8; bottomPadding: 8; spacing: 10
            Repeater {
                model: [{ name: "Power saver", icon: "energy_savings_leaf", id: PowerProfile.PowerSaver }, { name: "Balanced", icon: "balance", id: PowerProfile.Balanced }, { name: "Performance", icon: "speed", id: PowerProfile.Performance }].filter(m => m.id !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
                Rectangle {
                    id: mode
                    required property var modelData
                    readonly property bool on: PowerProfiles.profile === modelData.id
                    width: (root.width - 28 - 20) / 3; height: 84; radius: on ? 28 : 18; color: on ? Theme.accent : Theme.surface
                    Behavior on color { CAnim {} }
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Column { anchors.centerIn: parent; spacing: 6; Icon { anchors.horizontalCenter: parent.horizontalCenter; text: mode.modelData.icon; size: 26; filled: mode.on; color: mode.on ? Theme.accentText : Theme.variant } Label { text: mode.modelData.name; bold: mode.on; color: mode.on ? Theme.accentText : Theme.text } }
                    StateLayer { onClicked: PowerProfiles.profile = mode.modelData.id }
                }
            }
        }
        SetChoice { visible: Sys.hasBattery; title: "Ararya Shell saves power"; note: "No visualizer, blur or shadows, and shorter animations"; key: "saver"; options: [{ name: "On battery", value: "battery" }, { name: "Below 30%", value: "low" }, { name: "Always", value: "always" }, { name: "Never", value: "never" }] }
    }
    Group {
        visible: root.at !== ""
        title: "Battery health"
        SetRow {
            readonly property real part: Number(root.bat.Capacity ?? 0)
            title: part > 0 ? Math.round(part) + "% of what it held when new" : "Unknown"
            note: part <= 0 ? "" : `${Number(root.bat.EnergyFull).toFixed(0)} of ${Number(root.bat.EnergyFullDesign).toFixed(0)} Wh` + (Number(root.bat.ChargeCycles) > 0 ? `, ${root.bat.ChargeCycles} charges` : "") + (part < 60 ? ". Either it is worn out or it measures wrongly: let it run down to about 5% once and charge it to full without a break" : "")
            Rectangle { width: 160; height: 10; radius: 5; color: Theme.line; anchors.verticalCenter: parent.verticalCenter; Rectangle { height: 10; radius: 5; width: parent.width * Math.max(0.06, Math.min(1, Number(root.bat.Capacity ?? 0) / 100)); color: Number(root.bat.Capacity ?? 0) < 60 ? Theme.critical : Theme.accent } }
        }
        SetRow {
            visible: root.bat.ChargeThresholdSupported === "true"
            title: "Stop charging early"; note: root.bad || `Holds at ${root.bat.ChargeEndThreshold}% and starts again at ${root.bat.ChargeStartThreshold}%. The battery lives longer when it is plugged in most of the day`
            Toggle { on: root.bat.ChargeThresholdEnabled === "true"; onToggled: { limit.command = ["busctl", "call", "org.freedesktop.UPower", root.at, "org.freedesktop.UPower.Device", "EnableChargeThreshold", "b", on ? "false" : "true"]; limit.running = true; } }
        }
    }
    Group {
        visible: Sys.lightMax > 0
        title: "Screen"
        SetRow { title: "Brightness"; Slider { width: 260; anchors.verticalCenter: parent.verticalCenter; value: Sys.light / 100; onMoved: v => Sys.setLight(v); onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05) } Label { width: 42; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: Sys.light + "%"; color: Theme.variant } }
        SetRow { title: "Night light"; Toggle { on: Night.on; onToggled: Night.toggle() } }
    }
    Group {
        title: "When you are away"
        PickRow { title: "Lock after"; value: Config.s.idleLock; options: root.mins; onPicked: v => Config.s.idleLock = v }
        PickRow { title: "Turn the screen off after"; value: Config.s.idleScreen; options: root.mins; onPicked: v => Config.s.idleScreen = v }
        PickRow { visible: Sys.hasBattery; title: "Sleep after, on battery"; value: Config.s.idleSleep; options: root.mins.filter(m => m.value !== 2); onPicked: v => Config.s.idleSleep = v }
        PickRow { title: Sys.hasBattery ? "Sleep after, plugged in" : "Sleep after"; value: Config.s.idleSleepAc; options: root.mins.filter(m => m.value !== 2); onPicked: v => Config.s.idleSleepAc = v }
        Label { leftPadding: 18; bottomPadding: 12; topPadding: 2; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Playing a video keeps the computer awake." }
    }
    Repeater {
        model: UPower.devices.values.filter(d => !d.isLaptopBattery && d.isPresent && d.percentage > 0 && d.type !== UPowerDeviceType.LinePower).length ? [0] : []
        Group {
            title: "Other batteries"
            Repeater { model: ScriptModel { values: UPower.devices.values.filter(d => !d.isLaptopBattery && d.isPresent && d.percentage > 0 && d.type !== UPowerDeviceType.LinePower) } SetRow { required property var modelData; title: modelData.model || "Device"; Label { anchors.verticalCenter: parent.verticalCenter; text: Math.round(modelData.percentage * 100) + "%"; color: Theme.variant } } }
        }
    }
}
