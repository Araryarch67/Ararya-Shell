pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.services

// Screen recording through wf-recorder, into ~/Videos/Recordings
Singleton {
    id: root
    readonly property bool on: rec.running
    property int seconds: 0
    property string file: ""
    property bool saving: false
    property string films: Quickshell.env("HOME") + "/Videos"      // the folder has another name in other languages
    Process { running: true; command: ["xdg-user-dir", "VIDEOS"]; stdout: StdioCollector { onStreamFinished: { const d = text.trim(); if (d && d !== Quickshell.env("HOME")) root.films = d; } } }
    readonly property string clock: `${String(Math.floor(seconds / 60)).padStart(2, "0")}:${String(seconds % 60).padStart(2, "0")}`

    // place: "x,y wxh" in the whole desktop, or empty for all of the monitor
    function start(monitor, place) {
        if (on) return;
        const sound = Config.s.recSound === "none" ? "" : Config.s.recSound === "mic" ? Pipewire.defaultAudioSource?.name ?? "" : Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.name + ".monitor" : "";
        const dir = (Quickshell.env("XDG_VIDEOS_DIR") || films) + "/Recordings";
        file = `${dir}/${Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss")}.mp4`;
        seconds = 0;
        rec.command = ["setpriv", "--pdeathsig", "INT", "sh", "-c", 'mkdir -p "$1"; shift; exec "$@"', "sh", dir, "wf-recorder", "-y",
            ...(place ? ["-g", place] : ["-o", monitor]), ...(sound ? [`--audio=${sound}`] : []),
            "-c", "libx264", "-p", "preset=veryfast", "-p", "crf=21", "-F", "scale=trunc(iw/2)*2:trunc(ih/2)*2", "-x", "yuv420p", "-f", file];
        rec.running = true;
    }
    function stop() { if (on) { saving = true; rec.signal(2); } }
    PwObjectTracker { objects: [Pipewire.defaultAudioSource, Pipewire.defaultAudioSink] }
    Timer { running: root.on && !root.saving; interval: 1000; repeat: true; onTriggered: root.seconds++ }
    Process {
        id: rec
        stderr: StdioCollector { id: said }
        onExited: code => {
            const good = root.saving && code === 0;
            root.saving = false;
            if (good) Score.add("films");
            if (good) Quickshell.execDetached(["sh", "-c", 'a=$(notify-send -a "Screen recorder" -i video-x-generic -A default=Play -A folder="Show folder" "Recording saved" "$2, in Videos/Recordings"); case "$a" in default) xdg-open "$1";; folder) xdg-open "$(dirname "$1")";; esac', "sh", root.file, root.clock]);
            else Quickshell.execDetached(["notify-send", "-u", "critical", "Recording failed", code === 127 ? "The package wf-recorder is missing" : said.text.trim().split("\n").pop().slice(0, 200)]);
        }
    }
}
