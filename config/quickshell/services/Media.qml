pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    function clock(s) {
        s = Math.max(0, Math.floor(s || 0));
        const m = Math.floor(s / 60) % 60, h = Math.floor(s / 3600);
        return `${h ? h + ":" + String(m).padStart(2, "0") : m}:${String(s % 60).padStart(2, "0")}`;
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: Shell.open === "dashboard" && root.playing
        onTriggered: root.player.positionChanged()
    }
}
