pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    function skip(s) { if (player?.canSeek) player.position = Math.max(0, Math.min(player.length || 1e9, player.position + s)); }
    function clock(s) {
        s = Math.max(0, Math.floor(s || 0));
        const m = Math.floor(s / 60) % 60, h = Math.floor(s / 3600);
        return `${h ? h + ":" + String(m).padStart(2, "0") : m}:${String(s % 60).padStart(2, "0")}`;
    }
    // the words: only while you look at them
    property var lyrics: null
    property bool searching: false
    readonly property bool wanted: Config.s.lyrics && Shell.open === "dashboard" && Shell.tab === 1
    readonly property string song: player ? JSON.stringify([player.trackTitle ?? "", player.trackArtist ?? "", player.trackAlbum ?? "", String(Math.round(player.lengthSupported ? player.length : 0)), String(player.metadata?.["xesam:url"] ?? "")]) : ""
    property string had: ""
    onWantedChanged: seek.restart()
    onSongChanged: { if (song !== had) lyrics = null; seek.restart(); }
    Timer { id: seek; interval: 400; onTriggered: root.find() }       // the length often comes a moment after the title
    function find() {
        if (!wanted || song === "" || song === had && lyrics || words.running) return;
        had = song; lyrics = null; searching = true;
        words.command = ["python3", "-I", Quickshell.shellPath("scripts/lyrics.py"), ...JSON.parse(song)]; words.running = true;
    }
    Process {
        id: words
        stdout: StdioCollector { id: said }
        onExited: {
            root.searching = false;
            if (root.song !== root.had) { root.find(); return; }
            try { root.lyrics = JSON.parse(said.text); } catch (e) { root.lyrics = { error: "No lyrics" }; }
        }
    }
    Timer {
        interval: root.wanted && root.lyrics?.synced ? 200 : 1000; repeat: true; triggeredOnStart: true
        running: Shell.open === "dashboard" && root.playing
        onTriggered: root.player.positionChanged()
    }
}
