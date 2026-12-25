import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config
import qs.components
import qs.services
import qs.modules.popouts

// The bottom right corner: what came in, and the switches you use most
FocusScope {
    id: root
    property real room: 900
    implicitWidth: 400
    implicitHeight: news.implicitHeight + 16 + knobs.implicitHeight
    focus: true
    Keys.onPressed: ev => nav.press(ev)
    Keys.onReleased: ev => nav.release(ev)
    Navigator { id: nav }

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var cable: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var net: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var blue: Bluetooth.defaultAdapter
    readonly property var ears: Bluetooth.devices.values.filter(d => d.connected)
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null
    PwObjectTracker { objects: Pipewire.defaultAudioSource ? [Pipewire.defaultAudioSource] : [] }
    function go(f) { Shell.close(); Shell.later(f); }       // the panel leaves first
    function side(name) { Shell.close(); Shell.later(() => Shell.popout(name)); }

    Center { id: news; slim: true; width: parent.width; height: implicitHeight; room: Math.max(170, root.room - knobs.implicitHeight - 16) }

    // wide: the switch on the left, the list behind the arrow
    component Wide: Rectangle {
        id: wide
        property string icon
        property string name
        property string note
        property bool on: false
        property bool more: true
        signal flip()
        signal list()
        width: (root.width - 8) / 2; height: 60; radius: on ? 30 : 18
        color: on ? Theme.accent : Theme.card
        opacity: enabled ? 1 : 0.4
        Behavior on radius { Anim { type: Anim.FastSpatial } }
        Behavior on color { CAnim {} }
        readonly property color ink: on ? Theme.accentText : Theme.text
        Icon { id: sign; x: 16; anchors.verticalCenter: parent.verticalCenter; text: wide.icon; size: 21; filled: wide.on; color: wide.on ? wide.ink : Theme.accent }
        Column {
            anchors { left: sign.right; leftMargin: 11; right: parent.right; rightMargin: wide.more ? 40 : 14; verticalCenter: parent.verticalCenter }
            Label { width: parent.width; elide: Text.ElideRight; text: wide.name; color: wide.ink; font.pixelSize: Theme.px(13) }
            Label { width: parent.width; elide: Text.ElideRight; text: wide.note; color: wide.ink; opacity: 0.75; font.pixelSize: Theme.px(11) }
        }
        StateLayer { tint: wide.ink; onClicked: wide.flip() }
        IconButton { visible: wide.more; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } icon: "chevron_right"; tone: wide.ink; onClicked: wide.list() }
    }
    // a connected group: round at its ends, the pressed one squeezes
    component Knob: Rectangle {
        id: knob
        property int at
        property int of
        property string icon
        property string word
        property bool on: false
        signal clicked()
        width: (parent.width - (of - 1) * 3) / of; height: 58
        readonly property real inner: touch.pressed ? 5 : 10
        topLeftRadius: on || at === 0 ? 24 : inner; bottomLeftRadius: topLeftRadius
        topRightRadius: on || at === of - 1 ? 24 : inner; bottomRightRadius: topRightRadius
        color: on ? Theme.accent : Theme.card
        opacity: enabled ? 1 : 0.4
        Behavior on topLeftRadius { Anim { type: Anim.FastSpatial } }
        Behavior on topRightRadius { Anim { type: Anim.FastSpatial } }
        Behavior on color { CAnim {} }
        Column {
            anchors.centerIn: parent; spacing: 2
            Icon { anchors.horizontalCenter: parent.horizontalCenter; text: knob.icon; size: 20; filled: knob.on; color: knob.on ? Theme.accentText : Theme.text }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: knob.word; font.pixelSize: Theme.px(10); color: knob.on ? Theme.accentText : Theme.dim }
        }
        StateLayer { id: touch; radius: 24; tint: knob.on ? Theme.accentText : Theme.text; onClicked: knob.clicked() }
    }

    Column {
        id: knobs
        anchors { top: news.bottom; topMargin: 16 }
        width: parent.width; spacing: 8
        Rectangle { width: parent.width; height: 1; color: Theme.line }
        Item { width: 1; height: 1 }
        Row {
            spacing: 8
            Wide {
                enabled: !!root.wifi || !!root.cable
                on: !!root.cable && !root.wifi || !!root.wifi && Networking.wifiEnabled
                icon: root.cable ? "lan" : on ? "wifi" : "wifi_off"; name: root.cable && !root.net ? "Ethernet" : "Wi-Fi"
                note: root.net ? root.net.name : root.cable ? "Connected" : !root.wifi ? "No adapter" : on ? "Not connected" : "Off"
                onFlip: if (root.wifi) Networking.wifiEnabled = !Networking.wifiEnabled; else root.side("network")
                onList: root.side("network")
            }
            Wide {
                enabled: !!root.blue
                on: root.blue?.enabled ?? false
                icon: on ? "bluetooth" : "bluetooth_disabled"; name: "Bluetooth"
                note: !root.blue ? "No adapter" : !on ? "Off" : root.ears.length > 1 ? root.ears.length + " devices" : root.ears[0]?.name ?? "On"
                onFlip: root.blue.enabled = !root.blue.enabled
                onList: root.side("bluetooth")
            }
        }
        Row {
            spacing: 8
            Wide { on: Awake.on; more: false; icon: "coffee"; name: "Keep awake"; note: on ? "Stays on until you switch it off" : "Sleeps as usual"; onFlip: Awake.toggle() }
            Wide { on: Notifs.dnd; icon: on ? "do_not_disturb_on" : "notifications"; name: "Do not disturb"; note: !on ? "Off" : Notifs.until < 0 ? "Until you switch it off" : "Until " + Qt.formatTime(new Date(Notifs.until), "HH:mm"); onFlip: Notifs.quiet(on ? 0 : -1); onList: { Shell.close(); Shell.later(() => Shell.show("notifs")); } }
        }
        Row {
            width: parent.width; spacing: 3
            Knob { at: 0; of: 6; icon: "bedtime"; word: "Night"; on: Night.on; onClicked: Night.toggle() }
            Knob { at: 1; of: 6; icon: root.mic?.muted ? "mic_off" : "mic"; word: "Mic"; on: !!root.mic && !root.mic.muted; enabled: !!root.mic; onClicked: root.mic.muted = !root.mic.muted }
            Knob { at: 2; of: 6; icon: "radio_button_checked"; word: Recorder.on ? Recorder.clock : "Record"; on: Recorder.on; onClicked: Recorder.on ? Recorder.stop() : root.go(() => Shell.shot("record")) }
            Knob { at: 3; of: 6; icon: "screenshot_region"; word: "Capture"; onClicked: root.go(() => Shell.shot("area")) }
            Knob {
                at: 4; of: 6
                readonly property int mode: PowerProfiles.profile
                icon: mode === PowerProfile.PowerSaver ? "energy_savings_leaf" : mode === PowerProfile.Performance ? "speed" : "balance"
                word: mode === PowerProfile.PowerSaver ? "Saver" : mode === PowerProfile.Performance ? "Fast" : "Balanced"
                onClicked: PowerProfiles.profile = mode === PowerProfile.PowerSaver ? PowerProfile.Balanced : mode === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.PowerSaver
            }
            Knob { at: 5; of: 6; icon: "settings"; word: "Settings"; onClicked: root.go(() => Shell.settings = true) }
        }
        Level { icon: Sys.volumeIcon; value: Sys.volume / 100; off: Sys.muted; onMoved: v => Sys.setVolume(v); onScrolled: s => Sys.changeVolume(s); onIconClicked: Sys.toggleMute() }
        Level { visible: Sys.lightMax > 0; icon: Sys.lightIcon; value: Sys.light / 100; onMoved: v => Sys.setLight(v); onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05) }
    }
}
