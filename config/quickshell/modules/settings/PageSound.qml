import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services
import qs.modules.popouts

Column {
    id: root
    spacing: 18
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.name.startsWith("ararya-eq"))
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var apps: nodes.filter(n => n.type === PwNodeType.AudioOutStream)
    readonly property var mics: nodes.filter(n => n.type === PwNodeType.AudioInStream && !/cava|ararya|peak/i.test(n.name + (n.properties["application.name"] ?? "") + n.description))
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    property var cards: []
    function label(n) { return Sys.device(n); }
    function app(n) { return n.properties["application.name"] || label(n); }
    function sign(n, mic) { return /bluez/.test(n.name) ? "headphones" : /hdmi/i.test(n.name) ? "tv" : /usb/i.test(n.name) ? "usb" : mic ? "mic" : "speaker"; }
    PwObjectTracker { objects: root.nodes }

    // what each sound card can do, asked again when something is plugged in
    Process {
        id: ask
        running: true
        command: ["pactl", "-f", "json", "list", "cards"]
        stdout: StdioCollector {
            onStreamFinished: {
                let l; try { l = JSON.parse(text); } catch (e) { return; }
                root.cards = l.map(c => ({ id: c.name, name: c.properties["device.description"] || c.name, now: c.active_profile, list: Object.entries(c.profiles).filter(([k, p]) => p.available !== false || k === c.active_profile).sort((a, b) => b[1].priority - a[1].priority).slice(0, 8).map(([k, p]) => ({ name: p.description.replace(/ \+ /g, " and "), value: k })) })).filter(c => c.list.length > 1);
            }
        }
    }
    Process { id: tell; onExited: ask.running = true }
    onSinksChanged: again.restart()
    onSourcesChanged: again.restart()
    Timer { id: again; interval: 500; onTriggered: ask.running = true }

    component Loud: SetRow {
        id: loud
        property var node
        property string on
        property string off
        property real most: 1
        readonly property var a: node?.audio ?? null
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: loud.a?.muted ? loud.off : loud.on; tone: loud.a?.muted ? Theme.dim : Theme.accent; onClicked: if (loud.a) loud.a.muted = !loud.a.muted }
        Slider { width: 230; anchors.verticalCenter: parent.verticalCenter; value: (loud.a?.volume ?? 0) / loud.most; off: loud.a?.muted ?? true; onMoved: v => { if (loud.a) loud.a.volume = v * loud.most; } onScrolled: s => { if (loud.a) loud.a.volume = Math.max(0, Math.min(loud.most, loud.a.volume + s * 0.05)); } }
        Label { width: 42; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: Math.round((loud.a?.volume ?? 0) * 100) + "%"; color: Theme.variant }
    }
    component Dev: Item {
        id: dev
        property var node
        property bool mic: false
        readonly property bool on: (mic ? root.source : root.sink) === node
        width: root.width; height: 50
        Row2 { x: 6; y: 2; width: parent.width - 12; icon: root.sign(dev.node, dev.mic); title: root.label(dev.node); selected: dev.on; end: dev.on ? "check" : ""; onClicked: { if (dev.mic) Pipewire.preferredDefaultAudioSource = dev.node; else Pipewire.preferredDefaultAudioSink = dev.node; } }
    }

    Group {
        title: "Output"
        Loud { title: "Volume"; node: root.sink; on: "volume_up"; off: "volume_off"; most: Sys.loudest }
        Repeater { model: ScriptModel { values: root.sinks } Dev { required property var modelData; node: modelData } }
        SetToggle { title: "Louder than 100%"; note: "Up to 150%. Quiet videos get louder, but it can crackle"; key: "boost" }
        SetRow { title: "Test the speakers"; Btn { icon: "speaker"; word: "Left"; onClicked: Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/audio-channel-front-left.oga"]) } Btn { icon: "speaker"; word: "Right"; onClicked: Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/audio-channel-front-right.oga"]) } }
    }
    Group {
        title: "Microphone"
        Loud { visible: !!root.source; title: "Volume"; node: root.source; on: "mic"; off: "mic_off" }
        SetRow {
            visible: !!root.source
            title: "Say something"; note: "The bar moves when the microphone hears you"
            PwNodePeakMonitor { id: ear; node: root.source; enabled: root.visible && !!root.source }
            Rectangle {
                width: 282; height: 10; radius: 5; color: Theme.line; anchors.verticalCenter: parent.verticalCenter
                Rectangle { height: 10; radius: 5; color: Theme.accent; width: Math.max(10, parent.width * Math.min(1, Math.sqrt(ear.peak ?? 0))); Behavior on width { NumberAnimation { duration: 90 } } }
            }
        }
        Repeater { model: ScriptModel { values: root.sources } Dev { required property var modelData; node: modelData; mic: true } }
        Label { visible: root.sources.length === 0; leftPadding: 18; height: 44; verticalAlignment: Text.AlignVCenter; text: "No microphone found"; color: Theme.dim }
    }
    Group {
        title: "Apps"
        Label { visible: root.apps.length + root.mics.length === 0; leftPadding: 18; height: 44; verticalAlignment: Text.AlignVCenter; text: "Nothing is playing right now"; color: Theme.dim }
        Repeater { model: ScriptModel { values: root.apps } Loud { required property var modelData; node: modelData; title: root.app(modelData); note: modelData.properties["media.name"] ?? ""; on: "volume_up"; off: "volume_off" } }
        Repeater { model: ScriptModel { values: root.mics } Loud { required property var modelData; node: modelData; title: root.app(modelData); note: "Uses the microphone"; on: "mic"; off: "mic_off" } }
    }
    Column { width: root.width; spacing: 8; Label { leftPadding: 18; text: "Equalizer"; color: Theme.accent; bold: true } Rectangle { width: root.width; height: eq.implicitHeight + 28; radius: 20; color: Theme.card; Equalizer { id: eq; x: 18; y: 14; width: parent.width - 36 } } }
    Group {
        visible: root.cards.length > 0
        title: "What each device does"
        Repeater { model: root.cards; PickRow { required property var modelData; title: modelData.name; value: modelData.now; options: modelData.list; onPicked: v => { tell.command = ["pactl", "set-card-profile", modelData.id, v]; tell.running = true; } } }
    }
}
