pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import Quickshell.Services.Mpris

Singleton {
    id: root
    // the one that plays. Paused, it stays that one, and does not make way for an app with nothing to play
    readonly property var heard: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var last: null
    onHeardChanged: if (heard) last = heard
    readonly property var player: heard ?? Mpris.players.values.find(p => p === last) ?? Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Paused) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, position / player.length) : 0
    // seconds into the song. What an older Riflay tells everyone (MPRIS) is up to a second late, so it is asked directly
    property real tick: 0
    readonly property real position: riflay ? Math.min(player.length || 1e9, rif.at + (rif.runs ? Math.max(0, tick - rif.got) / 1000 : 0)) : player?.position ?? 0
    function seek(s) {
        if (!player?.canSeek) return;
        s = Math.max(0, Math.min(player.length || 1e9, s));
        if (riflay) { tick = Date.now(); tell("seek", s, s.toFixed(2), { at: s, got: tick }); } else player.position = s;
    }
    function skip(s) { seek(position + s); }
    function clock(s) {
        s = Math.max(0, Math.floor(s || 0));
        const m = Math.floor(s / 60) % 60, h = Math.floor(s / 3600);
        return `${h ? h + ":" + String(m).padStart(2, "0") : m}:${String(s % 60).padStart(2, "0")}`;
    }
    // ---- shuffle and repeat. Riflay before 2.2.8+6 does not take them the common way (MPRIS), but its own command does
    readonly property bool aged: player?.identity === "Riflay" && !player.shuffleSupported
    readonly property bool riflay: aged && rif !== null
    property var rif: null                 // { shuffle, repeat, at, got, runs }, as Riflay tells it
    readonly property bool canShuffle: riflay || (player?.shuffleSupported ?? false) && player.canControl
    readonly property bool canLoop: riflay || !aged && (player?.loopSupported ?? false) && player.canControl
    readonly property bool shuffled: riflay ? rif.shuffle : player?.shuffle ?? false
    readonly property string loop: riflay ? rif.repeat : player?.loopState === MprisLoopState.Track ? "one" : player?.loopState === MprisLoopState.Playlist ? "all" : "off"
    function shuffle() { if (riflay) tell("shuffle", !rif.shuffle, rif.shuffle ? "off" : "on"); else player.shuffle = !player.shuffle; }
    function repeat() {
        const next = ({ off: "all", all: "one", one: "off" })[loop];
        if (riflay) tell("repeat", next, next);
        else player.loopState = next === "all" ? MprisLoopState.Playlist : next === "one" ? MprisLoopState.Track : MprisLoopState.None;
    }
    property var orders: []
    function tell(what, value, word, more) {
        rif = Object.assign({}, rif, more ?? { [what]: value });       // the button answers at once, Riflay a moment later
        orders = orders.filter(o => o[0] !== what).concat([[what, word]]);
        ask();
    }
    function ask() {
        if (cli.running) return;
        const o = orders[0] ?? ["status"];
        orders = orders.slice(1);
        cli.command = ["riflay-cli", "--timeout", "4", ...o]; cli.running = true;
    }
    Process {
        id: cli
        stdout: StdioCollector { id: told }
        onExited: {
            if (root.orders.length) { root.ask(); return; }
            try { const r = JSON.parse(told.text).result; root.rif = { shuffle: r.shuffle === true, repeat: r.repeat ?? "off", at: (r.positionMs ?? 0) / 1000, got: Date.now(), runs: r.playing === true && !r.buffering }; root.tick = root.rif.got; } catch (e) { root.rif = null; }
        }
    }
    Timer {
        id: often
        interval: 1000; repeat: true; triggeredOnStart: true
        running: Shell.open === "dashboard" && Shell.tab < 2 && root.aged
        onTriggered: root.ask()
    }
    onPlayingChanged: if (often.running) ask()
    // the words: only while you look at them
    property var lyrics: null
    property bool searching: false
    readonly property bool wanted: Config.s.lyrics && Shell.open === "dashboard" && Shell.tab === 1
    readonly property string song: player ? JSON.stringify([player.trackTitle ?? "", player.trackArtist ?? "", player.trackAlbum ?? "", String(Math.round(player.lengthSupported ? player.length : 0)), String(player.metadata?.["xesam:url"] ?? "")]) : ""
    property string had: ""
    onWantedChanged: look.restart()
    onSongChanged: { if (often.running) ask(); if (song !== had) lyrics = null; look.restart(); }
    Timer { id: look; interval: 400; onTriggered: root.find() }       // the length often comes a moment after the title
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
        interval: Shell.tab < 2 ? 200 : 1000; repeat: true; triggeredOnStart: true
        running: Shell.open === "dashboard" && root.playing
        onTriggered: if (root.riflay) root.tick = Date.now(); else root.player.positionChanged()
    }
}
