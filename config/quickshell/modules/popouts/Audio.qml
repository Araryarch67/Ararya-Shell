import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

Column {
    id: root
    width: 340
    spacing: 6
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.name.startsWith("ararya-eq"))
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var apps: nodes.filter(n => n.type === PwNodeType.AudioOutStream)
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null
    function clamp(v) { return Math.max(0, Math.min(1, v)); }
    function label(n) { return n.description || n.nickname || n.name; }
    PwObjectTracker { objects: root.nodes }

    Head {
        title: "Sound"
        IconButton { icon: "tune"; onClicked: { Shell.close(); Quickshell.execDetached(["pavucontrol"]); } }
    }
    Level {
        icon: Sys.volumeIcon; value: Sys.volume / 100; off: Sys.muted
        onMoved: v => Sys.setVolume(v)
        onScrolled: s => Sys.changeVolume(s)
        onIconClicked: Sys.toggleMute()
    }
    Repeater {
        model: ScriptModel { values: root.sinks }
        Row2 {
            required property var modelData
            width: root.width
            icon: /bluez/.test(modelData.name) ? "headphones" : (/hdmi/i.test(modelData.name) ? "tv" : "speaker")
            title: root.label(modelData)
            selected: Pipewire.defaultAudioSink === modelData
            end: selected ? "check" : ""
            onClicked: Pipewire.preferredDefaultAudioSink = modelData
        }
    }

    Equalizer {}

    Section { visible: root.sources.length > 0; text: "Microphone" }
    Level {
        visible: !!root.mic
        icon: root.mic?.muted ? "mic_off" : "mic"
        value: root.mic?.volume ?? 0
        off: root.mic?.muted ?? true
        onMoved: v => root.mic.volume = v
        onScrolled: s => root.mic.volume = root.clamp(root.mic.volume + s * 0.05)
        onIconClicked: root.mic.muted = !root.mic.muted
    }
    Repeater {
        model: ScriptModel { values: root.sources.length > 1 ? root.sources : [] }
        Row2 {
            required property var modelData
            width: root.width
            icon: "mic"
            title: root.label(modelData)
            selected: Pipewire.defaultAudioSource === modelData
            end: selected ? "check" : ""
            onClicked: Pipewire.preferredDefaultAudioSource = modelData
        }
    }

    Section { visible: root.apps.length > 0; text: "Apps" }
    Repeater {
        model: ScriptModel { values: root.apps.slice(0, 4) }
        Column {
            id: app
            required property var modelData
            width: root.width
            Label { x: 8; width: root.width - 16; elide: Text.ElideRight; text: app.modelData.properties["application.name"] ?? root.label(app.modelData) }
            Level {
                icon: app.modelData.audio?.muted ? "volume_off" : "volume_up"
                value: app.modelData.audio?.volume ?? 0
                off: app.modelData.audio?.muted ?? false
                onMoved: v => app.modelData.audio.volume = v
                onScrolled: s => app.modelData.audio.volume = root.clamp(app.modelData.audio.volume + s * 0.05)
                onIconClicked: app.modelData.audio.muted = !app.modelData.audio.muted
            }
        }
    }
}
