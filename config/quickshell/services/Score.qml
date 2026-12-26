pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// What happened in the arcade: counts, points and badges. Kept only on this computer.
Singleton {
    id: root
    readonly property alias keep: adapter
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/ararya"
    readonly property var badges: [
        { id: "coin", name: "First coin", note: "Finish a focus round", icon: "paid", stat: "rounds", goal: 1, points: 100 },
        { id: "regular", name: "Regular", note: "Finish 25 rounds", icon: "local_cafe", stat: "rounds", goal: 25, points: 500 },
        { id: "marathon", name: "Marathon", note: "Focus four hours in one day", icon: "directions_run", stat: "bestDay", goal: 240, points: 800 },
        { id: "streak", name: "On a roll", note: "Focus three days in a row", icon: "local_fire_department", stat: "bestStreak", goal: 3, points: 300 },
        { id: "week", name: "Seven nights", note: "Focus seven days in a row", icon: "calendar_month", stat: "bestStreak", goal: 7, points: 900 },
        { id: "owl", name: "After closing time", note: "Finish a round after midnight", icon: "dark_mode", stat: "nights", goal: 1, points: 200 },
        { id: "sweep", name: "Clean sweep", note: "Clear 1 GB in Disks or Dev", icon: "cleaning_services", stat: "swept", goal: 1e9, points: 200 },
        { id: "spotless", name: "Spotless", note: "Clear 10 GB in Disks or Dev", icon: "auto_awesome", stat: "swept", goal: 1e10, points: 600 },
        { id: "save", name: "Save point", note: "Make a backup of your files", icon: "save", stat: "backups", goal: 1, points: 300 },
        { id: "vault", name: "The vault", note: "Make 30 backups", icon: "lock", stat: "backups", goal: 30, points: 800 },
        { id: "parts", name: "New parts", note: "Update the system 10 times", icon: "deployed_code_update", stat: "updates", goal: 10, points: 300 },
        { id: "stage", name: "Stage builder", note: "Save a stage", icon: "view_quilt", stat: "stages", goal: 1, points: 150 },
        { id: "film", name: "Now showing", note: "Record the screen", icon: "movie", stat: "films", goal: 1, points: 100 },
        { id: "paint", name: "Redecorating", note: "Change the wallpaper 10 times", icon: "wallpaper", stat: "walls", goal: 10, points: 200 },
        { id: "life", name: "Extra life", note: "The shell falls over and gets up again", icon: "favorite", stat: "lives", goal: 1, points: 50 },
        { id: "keeper", name: "Night keeper", note: "Open up on 30 different days", icon: "key", stat: "days", goal: 30, points: 700 }]
    readonly property var won: badges.filter(b => adapter.won[b.id])
    readonly property int points: won.reduce((n, b) => n + b.points, 0) + (adapter.stats.focus ?? 0)
    function stat(name) { return adapter.stats[name] ?? 0; }
    function today() { return Qt.formatDate(new Date(), "yyyy-MM-dd"); }
    // a streak that was not kept up yesterday is over, also before the next round says so
    readonly property int streak: { seenDay; const d = new Date(); return [today(), Qt.formatDate(new Date(d.getFullYear(), d.getMonth(), d.getDate() - 1), "yyyy-MM-dd")].includes(adapter.lastDay) ? adapter.streak : 0; }
    readonly property string seenDay: adapter.seen
    function add(name, by = 1) { set(name, stat(name) + by); }
    function set(name, value) {
        if (stat(name) === value) return;
        adapter.stats = Object.assign({}, adapter.stats, { [name]: value });
        for (const b of badges) if (!adapter.won[b.id] && stat(b.stat) >= b.goal) {
            adapter.won = Object.assign({}, adapter.won, { [b.id]: Date.now() });
            Quickshell.execDetached(["notify-send", "-a", "Ararya Arcade", "Badge won: " + b.name, `${b.note}. +${b.points} points`]);
        }
    }
    // a finished round
    function round(minutes) {
        const now = new Date(), day = today(), last = adapter.lastDay;
        const before = Qt.formatDate(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1), "yyyy-MM-dd");
        const same = last === day;
        adapter.dayFocus = (same ? adapter.dayFocus : 0) + minutes;
        adapter.dayRounds = (same ? adapter.dayRounds : 0) + 1;
        adapter.streak = same ? adapter.streak : last === before ? adapter.streak + 1 : 1;
        adapter.lastDay = day;
        add("focus", minutes); add("rounds");
        set("bestDay", Math.max(stat("bestDay"), adapter.dayFocus));
        set("bestStreak", Math.max(stat("bestStreak"), adapter.streak));
        if (now.getHours() < 5) add("nights");
    }
    function opened() { if (adapter.seen !== today()) { adapter.seen = today(); add("days"); } }

    Process {
        id: made
        running: true
        command: ["mkdir", "-p", root.dir]
        onExited: { root.ready = true; root.opened(); if (Quickshell.env("ARARYA_BACK") === "1") root.add("lives"); }
    }
    property bool ready: false
    Timer { interval: 600000; running: true; repeat: true; onTriggered: root.opened() }
    FileView {
        id: file
        path: root.dir + "/score.json"
        blockLoading: true; printErrors: false
        onAdapterUpdated: save.restart()
        JsonAdapter {
            id: adapter
            property var stats: ({})
            property var won: ({})
            property string lastDay: ""
            property int dayFocus: 0
            property int dayRounds: 0
            property int streak: 0
            property string seen: ""
            property real lastUpdate: 0
            property var run: ({})          // the round that is going on, so a restart does not lose it
            property int minutes: 25
        }
    }
    Timer { id: save; interval: 300; onTriggered: if (root.ready) file.writeAdapter(); else restart() }
    Connections {
        target: Updates
        function onDataChanged() {
            const t = Updates.data.last ?? 0;
            if (!t || t === adapter.lastUpdate) return;
            if (adapter.lastUpdate) root.add("updates");
            adapter.lastUpdate = t;
        }
    }
    Connections { target: Wallpapers; function onCurrentChanged() { if (settled.done) root.add("walls"); } }
    Timer { id: settled; property bool done: false; running: true; interval: 4000; onTriggered: done = true }
}
