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
    // ---- shuffle and repeat. Riflay does not take them the common way (MPRIS), but its own command does
    readonly property bool riflay: player?.identity === "Riflay" && rif !== null
    property var rif: null                 // { shuffle, repeat }, as Riflay tells it
    readonly property bool canShuffle: riflay || (player?.shuffleSupported ?? false) && player.canControl
    readonly property bool canLoop: riflay || player?.identity !== "Riflay" && (player?.loopSupported ?? false) && player.canControl
    readonly property bool shuffled: riflay ? rif.shuffle : player?.shuffle ?? false
    readonly property string loop: riflay ? rif.repeat : player?.loopState === MprisLoopState.Track ? "one" : player?.loopState === MprisLoopState.Playlist ? "all" : "off"
    function shuffle() { if (riflay) tell("shuffle", !rif.shuffle, rif.shuffle ? "off" : "on"); else player.shuffle = !player.shuffle; }
    function repeat() {
        const next = ({ off: "all", all: "one", one: "off" })[loop];
        if (riflay) tell("repeat", next, next);
        else player.loopState = next === "all" ? MprisLoopState.Playlist : next === "one" ? MprisLoopState.Track : MprisLoopState.None;
    }
    property var orders: []
    function tell(what, value, word) {
        rif = Object.assign({}, rif, { [what]: value });       // the button answers at once, Riflay a moment later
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
            try { const r = JSON.parse(told.text).result; root.rif = { shuffle: r.shuffle === true, repeat: r.repeat ?? "off" }; } catch (e) { root.rif = null; }
        }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: Shell.open === "dashboard" && Shell.tab === 1 && root.player?.identity === "Riflay"
        onTriggered: root.ask()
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
