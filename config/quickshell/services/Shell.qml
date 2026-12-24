pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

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
    property int settingsPage: 0
    property string hyprSection: ""    // category on the Hyprland page
    property bool placing: false       // moving the visualizer by hand
    property bool back: false          // return to Settings afterwards
    function place() { close(); back = settings; settings = false; placing = true; }
    onPlacingChanged: if (!placing && back) { back = false; settings = true; }

    function show(name, hover = false, screen = "") {
        monitor = screen || (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name);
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
    readonly property var popouts: ["audio", "network", "bluetooth", "battery"]
    property real popAt: 0
    function popout(name, y = 0) {
        if (!popouts.includes(name)) return;
        if (open === name) { close(); return; }
        popAt = y;
        show(name);
    }
    function close() { open = ""; peek = false; }
}
