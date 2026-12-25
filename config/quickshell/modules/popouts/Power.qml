import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.components
import qs.services

Column {
    id: root
    width: 320
    spacing: 8
    function span(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return h > 0 ? `${h} h ${m} min` : `${m} min`;
    }
    Head { title: "Battery"; IconButton { icon: "tune"; onClicked: Shell.setUp("power") } }
    Rectangle {
        width: root.width; height: 92; radius: 20
        color: Theme.card
        Battery {
            id: big
            x: 18; width: 92; height: 48
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            anchors { left: big.right; leftMargin: 18; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            Label { text: Sys.battery + "%"; color: Sys.low ? Theme.critical : Theme.text; bold: true; font.pixelSize: Theme.px(28) }
            Label {
                width: parent.width; elide: Text.ElideRight
                color: Theme.variant
                text: {
                    const d = Sys.dev;
                    if (Sys.plugged) return d?.timeToFull > 0 ? "Full in " + root.span(d.timeToFull) : (Sys.battery >= 98 ? "Full, plugged in" : "Plugged in");
                    return d?.timeToEmpty > 0 ? root.span(d.timeToEmpty) + " left" : "On battery";
                }
            }
        }
    }
    Section { text: "Power mode" }
    Repeater {
        model: [
            { name: "Power saver", icon: "energy_savings_leaf", id: PowerProfile.PowerSaver },
            { name: "Balanced", icon: "balance", id: PowerProfile.Balanced },
            { name: "Performance", icon: "speed", id: PowerProfile.Performance }
        ]
        Row2 {
            required property var modelData
            visible: modelData.id !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
            width: root.width
            icon: modelData.icon; title: modelData.name
            selected: PowerProfiles.profile === modelData.id
            end: selected ? "check" : ""
            onClicked: PowerProfiles.profile = modelData.id
        }
    }
    Section { visible: Sys.lightMax > 0; text: "Screen brightness" }
    Level {
        visible: Sys.lightMax > 0
        icon: Sys.lightIcon; value: Sys.light / 100
        onMoved: v => Sys.setLight(v)
        onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05)
    }
    Row2 { width: root.width; icon: "bedtime"; title: "Night light"; selected: Night.on; end: Night.on ? "check" : ""; onClicked: Night.toggle() }
}
