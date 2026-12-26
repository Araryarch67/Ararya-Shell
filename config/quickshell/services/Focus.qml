pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Focus rounds. While one runs, notifications wait; only critical ones come through.
Singleton {
    id: root
    property string phase: ""              // focus, rest, or nothing
    property bool paused: false
    property real ends: 0
    property int total: 0                  // seconds
    property int left: 0
    property var missed: []                // { app, title, time }
    readonly property bool on: phase === "focus"
    readonly property bool quiet: on && !paused
    readonly property string clock: `${String(Math.floor(left / 60)).padStart(2, "0")}:${String(left % 60).padStart(2, "0")}`

    function begin(what, minutes) {
        phase = what; paused = false; total = minutes * 60; left = total; ends = Date.now() + total * 1000;
        if (what === "focus") missed = [];
        keep();
    }
    function start(minutes) { Score.keep.minutes = minutes; begin("focus", minutes); }
    function pause() {
        if (!phase) return;
        if (paused) ends = Date.now() + left * 1000;
        paused = !paused; keep();
    }
    function more(minutes) { if (!phase) return; total += minutes * 60; left += minutes * 60; ends += minutes * 60000; keep(); }
    function stop() { phase = ""; paused = false; left = 0; keep(); }
    function toggle() { if (phase) pause(); else start(Score.keep.minutes); }
    function miss(app, title) { missed = [{ app: app || "Notification", title: title, time: new Date() }].concat(missed).slice(0, 50); }
    function keep() { Score.keep.run = phase ? { phase, paused, ends, total, left } : {}; }
    function say(title, body) { Quickshell.execDetached(["notify-send", "-a", "Ararya Arcade", title, body]); }
    function tick() {
        if (!phase || paused) return;
        left = Math.max(0, Math.round((ends - Date.now()) / 1000));
        if (left > 0) return;
        if (phase === "rest") { stop(); say("Break is over", "Another round? Press Super + O"); return; }
        const n = missed.length;
        Score.round(Math.round(total / 60));
        const rest = Score.keep.dayRounds % 4 === 0 ? 15 : 5;
        begin("rest", rest);
        say("Round finished", `Take ${rest} minutes.` + (n ? ` ${n} ${n === 1 ? "notification" : "notifications"} waited for you` : ""));
    }
    Timer { running: root.phase !== "" && !root.paused; interval: 500; repeat: true; onTriggered: root.tick() }
    Connections { target: Score; function onReadyChanged() { root.resume(); } }
    Component.onCompleted: if (Score.ready) resume()
    function resume() {
        const r = Score.keep.run;
        if (phase || !r.phase) return;
        phase = r.phase; paused = r.paused; ends = r.ends; total = r.total; left = r.left;
        if (!paused && Date.now() - ends > 600000) stop();      // it ended while the computer was off
    }
}
