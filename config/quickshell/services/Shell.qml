pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config

// Panel mana yang terbuka, dan di monitor mana
Singleton {
    id: root
    property string open: ""      // launcher, wallpaper, dashboard, session
    property string query: ""      // isi awal kolom cari launcher
    property int tab: 0            // tab dashboard
    property bool peek: false     // dibuka lewat hover: tidak mengambil keyboard
    property string monitor: Hyprland.focusedMonitor?.name ?? ""

    signal cheatsheet()
    property bool settings: false      // jendela setelan
    property bool disks: false         // Ararya Disks window
    property bool diskClean: false     // its page Clean up
    property bool updates: false       // Ararya Updates and Restore
    property int updatesPage: 0
    property bool monitoring: false    // Ararya Monitor
    property bool hub: false           // Ararya Hub, all of them together
    property bool walls: false         // wallpapers, yours and more
    property int wallsPage: 0
    property bool dev: false           // Ararya Dev
    property bool assist: false        // Ararya Assistant
    property string assistAsk          // what it is asked when it opens
    function help(q) { assistAsk = q; assist = true; }
    property bool store: false         // Ararya Store
    property string storeFind          // what it looks for when it opens
    function shop(q) { storeFind = q; store = true; }
    property string look               // the file that is being looked into (space in the file manager)
    property bool fonts: false         // Ararya Fonts
    property bool arcade: false        // Ararya Arcade
    property int arcadePage: 0
    property bool game: false          // Ararya Game
    property bool backup: false        // Ararya Backup
    property bool phone: false         // Ararya Phone
    property bool emulator: false      // Ararya Emulator
    property string pads: ""           // the Android machine whose keys, mouse and gamepad play now
    property bool runner: false        // Ararya Runner
    property string runFile            // what it opens, from a double click
    property bool welcome: Config.s.welcome   // the tour for a new owner
    signal shot(string mode)           // screenshot tools: area, draw, text, color, record
    // something to do once a panel has moved out of sight
    property var wait: null
    function later(f) { wait = f; pause.restart(); }
    Timer { id: pause; interval: 420 * Config.speed + 60; onTriggered: { const f = root.wait; root.wait = null; if (f) f(); } }
    property string settingsPage: "look"
    readonly property var pageIds: ["look", "bar", "panels", "displays", "shortcuts", "terminal", "colors", "visualizer", "gaming", "hyprland", "apps", "lock", "about"]    // for "settings page 3"
    function setUp(page) { close(); settingsPage = page; settings = true; }
    property string hyprSection: ""    // category on the Hyprland page
    property bool placing: false       // moving the visualizer by hand
    property bool back: false          // return to Settings afterwards
    function place() { close(); back = settings; settings = false; placing = true; }
    onPlacingChanged: if (!placing && back) { back = false; settings = true; }

    function show(name, hover = false, screen = "") {
        monitor = screen || (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
        peek = hover;
        open = name;
    }
    function toggle(name) {
        if (open === name && !peek) close();
        else show(name);
    }
    function launcher(text) {
        const same = open === "launcher" && query === text;
        if (same) { close(); return; }
        query = text;
        show("launcher");
    }
    // panel di sebelah bar: audio, network, bluetooth, battery
    readonly property var popouts: ["audio", "network", "bluetooth", "battery", "window", "tray", "usb"]
    property string about: ""        // the window the "window" panel is about
    property real popAt: 0
    function popout(name, y = 0) {
        if (!popouts.includes(name)) return;
        if (open === name) { if (peek) peek = false; else close(); return; }      // it was only there while you pointed at it: now it stays
        if (name === "window") {
            const here = Hyprland.focusedWorkspace?.toplevels.values ?? [];
            about = here.length ? (Hyprland.activeToplevel ?? here.find(t => t.activated) ?? here.find(t => t.wayland && t.wayland === ToplevelManager.activeToplevel) ?? here[0]).address : "";
        }
        popAt = y;
        show(name);
    }
    // pointing at an icon in the bar opens its panel, and leaving both closes it
    property string near: ""
    property real nearY: 0
    property string nearScreen: ""
    property bool inside: false
    readonly property bool hung: peek && popouts.includes(open)
    function point(name, on, y, screen) {
        if (on) { nearY = y; nearScreen = screen; near = name; } else if (near === name) near = "";
    }
    onNearChanged: { arrive.restart(); depart.restart(); }
    onInsideChanged: depart.restart()
    Timer { id: arrive; interval: root.hung ? 90 : 180; onTriggered: if (root.near !== "" && root.near !== root.open && Config.s.peekBar && (root.open === "" || root.hung)) { root.popAt = root.nearY; root.show(root.near, true, root.nearScreen); } }
    Timer { id: depart; interval: 420; onTriggered: if (root.near === "" && !root.inside && root.hung) root.close() }
    function close() { open = ""; peek = false; }
    // the screen it was open on has been unplugged
    Connections {
        target: Quickshell
        function onScreensChanged() { if (root.open !== "" && !Quickshell.screens.some(s => s.name === root.monitor)) root.close(); }
    }
    // windows have a fixed size, smaller on small screens
    function room(w, h) { const m = Hyprland.focusedMonitor; if (!m || !m.scale) return Qt.size(w, h); return Qt.size(Math.min(w, Math.max(640, Math.floor(m.width / m.scale) - 100)), Math.min(h, Math.max(420, Math.floor(m.height / m.scale) - 60))); }
}
