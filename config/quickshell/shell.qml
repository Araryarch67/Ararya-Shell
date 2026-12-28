//@ pragma UseQApplication
//@ pragma Env QSG_NO_DEPTH_BUFFER=1
//@ pragma Env QSG_NO_STENCIL_BUFFER=1
//@ pragma Env QT_AUDIO_BACKEND=pulseaudio
//@ pragma IconTheme Tela-circle-dark
// Ararya Shell: titik masuk
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.arcade
import qs.modules.auth
import qs.modules.background
import qs.modules.backup
import qs.modules.cheatsheet
import qs.modules.dev
import qs.modules.assist
import qs.modules.dialogs
import qs.modules.disks
import qs.modules.displays
import qs.modules.drawers
import qs.modules.emulator
import qs.modules.runner
import qs.modules.fonts
import qs.modules.store
import qs.modules.game
import qs.modules.hub
import qs.modules.look
import qs.modules.monitor
import qs.modules.overview
import qs.modules.phone
import qs.modules.screenshot
import qs.modules.settings
import qs.modules.share
import qs.modules.updates
import qs.modules.walls
import qs.modules.visualizer
import qs.modules.welcome

ShellRoot {
    readonly property var eq: Eq     // dinyalakan bersama shell
    readonly property var displays: Displays
    readonly property var clips: Clips
    readonly property var night: Night
    readonly property var updates: Updates
    readonly property var saver: Saver
    readonly property var idle: Idle
    // Pairing needs a helper that answers codes. It only runs while the Bluetooth page is open, and a minute longer
    readonly property bool pairing: Shell.open === "bluetooth" || Shell.settings && Shell.settingsPage === "bluetooth"
    onPairingChanged: if (pairing) { unpair.stop(); helper.running = true; } else unpair.restart()
    Timer { id: unpair; interval: 60000; onTriggered: helper.running = false }
    Process { id: helper; command: ["setpriv", "--pdeathsig", "TERM", "blueman-applet"] }
    // the power button opens the session menu (hyprland.lua) instead of switching off at once
    Process { running: true; command: ["setpriv", "--pdeathsig", "TERM", "systemd-inhibit", "--what=handle-power-key", "--who=Ararya Shell", "--why=The power button opens a menu", "--mode=block", "sleep", "infinity"] }
    Process { running: true; command: ["python3", "-I", Quickshell.shellPath("scripts/cursor.py"), "start"] }
    Process { running: true; command: ["python3", "-I", Quickshell.shellPath("scripts/wheel.py"), "start"] }
    readonly property var motion: Motion
    // what a closed window or panel leaves behind is swept once nothing has been open for a moment
    readonly property bool busy: Shell.open !== "" || Shell.look !== "" || Shell.settings || Shell.disks || Shell.updates || Shell.monitoring || Shell.hub || Shell.walls || Shell.dev || Shell.assist || Shell.fonts || Shell.store || Shell.game || Shell.emulator || Shell.pads !== "" || Shell.runner || Shell.arcade || Shell.backup || Shell.phone || Shell.welcome
    onBusyChanged: if (busy) sweep.stop(); else sweep.restart()
    Timer { id: sweep; interval: 5000; onTriggered: gc() }
    readonly property var score: Score
    readonly property var rounds: Focus
    readonly property var backup: Backup
    readonly property var phone: Phone
    readonly property var usb: Usb
    readonly property var startup: Startup
    Timer { running: Quickshell.env("ARARYA_BACK") === "1"; interval: 1500; onTriggered: Quickshell.execDetached(["notify-send", "-a", "Ararya Shell", "Still here", "The shell stopped unexpectedly and started again."]) }
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Background { screen: perScreen.modelData }
            Visualizer { screen: perScreen.modelData }
            Drawers { screen: perScreen.modelData }
        }
    }
    Exclusions {}
    Auth {}
    Cheatsheet {}
    Overview {}
    Switcher {}
    Screenshot {}
    Share {}
    Dialogs {}
    ConfigErrors {}
    Variants { model: Displays.naming ? Quickshell.screens : []; ScreenName {} }
    Variants { model: Displays.pending ? Quickshell.screens : []; Confirm {} }
    LazyLoader { active: Shell.settings; Settings {} }
    LazyLoader { active: Shell.disks; DiskWindow {} }
    LazyLoader { active: Shell.updates; UpdateWindow {} }
    LazyLoader { active: Shell.monitoring; MonitorWindow {} }
    LazyLoader { active: Shell.hub; HubWindow {} }
    LazyLoader { active: Shell.walls; WallWindow {} }
    LazyLoader { active: Shell.dev; DevWindow {} }
    LazyLoader { active: Shell.assist; AssistWindow {} }
    LazyLoader { active: Shell.look !== ""; LookWindow {} }
    LazyLoader { active: Shell.fonts; FontWindow {} }
    LazyLoader { active: Shell.store; StoreWindow {} }
    LazyLoader { active: Shell.game; GameWindow {} }
    LazyLoader { active: Shell.emulator; EmuWindow {} }
    LazyLoader { active: Shell.pads !== ""; Pads {} }
    LazyLoader { active: Shell.runner; RunnerWindow {} }
    LazyLoader { active: Shell.arcade; ArcadeWindow {} }
    LazyLoader { active: Shell.backup; BackupWindow {} }
    LazyLoader { active: Shell.phone; PhoneWindow {} }
    LazyLoader { active: Shell.welcome; Welcome {} }
    LazyLoader { active: Shell.placing; Placer {} }

    IpcHandler {
        target: "launcher"
        function toggle(): void { Shell.launcher(""); }
        function openMenu(): void { Shell.launcher(""); }
        function emoji(): void { Shell.launcher(":"); }
        function closeMenu(): void { if (Shell.open === "launcher") Shell.close(); }
    }
    IpcHandler {
        target: "usb"
        function toggle(): void { Shell.toggle("usb"); }
        function look(): void { Usb.refresh(); }
    }
    IpcHandler {
        target: "look"
        function file(path: string): void { Shell.look = Shell.look === path ? "" : path; }
        function close(): void { Shell.look = ""; }
    }
    IpcHandler {
        target: "theme"
        function toggle(): void { Shell.launcher(">theme "); }
        function set(id: string): void { Wallpapers.theme(id); }
        function get(): string { return Config.s.palette; }
    }
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { Shell.launcher(">wallpaper "); }
        function set(path: string): void { Wallpapers.apply(path); }
        function choose(path: string): void { Wallpapers.choose(path); }
        function hold(on: bool): void { Wallpapers.held = on; }
        function get(): string { return Wallpapers.picture(Wallpapers.current); }
        function style(name: string): void { Config.s.wallStyle = name === "none" ? "" : name; }
        function motion(name: string): void { Config.s.wallMove = name; }
        function styles(): void { Shell.wallsPage = 1; Shell.walls = true; }
        function more(): void { Shell.wallsPage = 2; Shell.walls = true; }
    }
    IpcHandler {
        target: "dashboard"
        function tab(n: int): void { Shell.tab = Math.max(0, Math.min(2, n)); }
        function toggle(): void { Shell.toggle("dashboard"); }
    }
    IpcHandler {
        target: "clipboard"
        function toggle(): void { Shell.toggle("clipboard"); }
    }
    IpcHandler {
        target: "night"
        function toggle(): void { Night.toggle(); }
        function get(): bool { return Night.on; }
        function again(): void { Night.again(); }
    }
    IpcHandler {
        target: "session"
        function toggle(): void { Shell.toggle("session"); }
    }
    IpcHandler {
        target: "quick"
        function toggle(): void { Shell.toggle("quick"); }
        function awake(): bool { Awake.toggle(); return Awake.on; }
    }
    IpcHandler {
        target: "panel"
        function toggle(name: string): void { Shell.popout(name); }
    }
    IpcHandler {
        target: "bar"
        function theme(side: string): string { if (!["left", "bottom", "right", "top"].includes(side)) return "left, bottom, right or top"; Shell.close(); Config.s.bar = side; return "ok"; }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { Shell.settings = !Shell.settings; }
        function page(n: int): void { Shell.setUp(Shell.pageIds[Math.max(0, Math.min(12, n))]); }
        function open(name: string): void { Shell.setUp(name); }
        function hyprland(section: string): void { Shell.hyprSection = section; Shell.settingsPage = "hyprland"; Shell.settings = true; }
    }
    IpcHandler {
        target: "disks"
        function toggle(): void { Shell.disks = !Shell.disks; }
        function clean(): void { Shell.diskClean = true; Shell.disks = true; }
    }
    IpcHandler {
        target: "updates"
        function toggle(): void { Shell.updatesPage = 0; Shell.updates = !Shell.updates; }
        function shell(): void { Shell.updatesPage = 3; Shell.updates = true; }
        function restore(): void { Shell.updatesPage = 1; Shell.updates = true; }
        function count(): int { return Updates.count; }
        function again(): void { Updates.check(); }
    }
    IpcHandler {
        target: "monitor"
        function toggle(): void { Shell.monitoring = !Shell.monitoring; }
    }
    IpcHandler {
        target: "dev"
        function toggle(): void { Shell.dev = !Shell.dev; }
    }
    IpcHandler {
        target: "assist"
        function toggle(): void { Shell.assist = !Shell.assist; }
        function ask(question: string): void { Shell.help(question); }
    }
    IpcHandler {
        target: "hub"
        function toggle(): void { Shell.hub = !Shell.hub; }
        function open(name: string): void { const p = name === "monitor" ? "monitoring" : name; if (["settings", "updates", "monitoring", "disks", "fonts", "store", "game", "emulator", "runner", "assist", "dev", "backup", "phone", "arcade", "hub"].includes(p)) Shell[p] = true; }
    }
    IpcHandler {
        target: "store"
        function toggle(): void { Shell.store = !Shell.store; }
        function find(words: string): void { Shell.shop(words); }
    }
    IpcHandler {
        target: "fonts"
        function toggle(): void { Shell.fonts = !Shell.fonts; }
    }
    IpcHandler {
        target: "sound"
        function step(n: int): void { Sys.changeVolume(n > 0 ? 1 : -1); }
    }
    IpcHandler {
        target: "game"
        function toggle(): void { Shell.game = !Shell.game; }
    }
    IpcHandler {
        target: "emulator"
        function toggle(): void { Shell.emulator = !Shell.emulator; }
        function pads(name: string): void { Shell.pads = Shell.pads === name ? "" : name; }
    }
    IpcHandler {
        target: "runner"
        function toggle(): void { Shell.runner = !Shell.runner; }
        function open(file: string): void { Shell.runFile = file; Shell.runner = true; }
    }
    IpcHandler {
        target: "arcade"
        function toggle(): void { Shell.arcade = !Shell.arcade; }
        function page(n: int): void { Shell.arcadePage = Math.max(0, Math.min(2, n)); Shell.arcade = true; }
        function stage(name: string): void { Stages.run("open", name); }
        function focus(minutes: int): void { if (minutes > 0) Focus.start(Math.min(240, minutes)); else Focus.stop(); }
    }
    IpcHandler {
        target: "backup"
        function toggle(): void { Shell.backup = !Shell.backup; }
        function run(): void { Backup.run(); }
    }
    IpcHandler {
        target: "phone"
        function toggle(): void { Shell.phone = !Shell.phone; }
    }
    IpcHandler {
        target: "welcome"
        function toggle(): void { Shell.welcome = !Shell.welcome; }
    }
    IpcHandler {
        target: "displays"
        function toggle(): void { Shell.toggle("displays"); }
        function mode(name: string): void { if (Displays.modes.some(m => m.id === name)) Displays.setMode(name); }
        function get(): string { return Displays.mode; }
    }
    IpcHandler {
        target: "visualizer"
        function toggle(): void { Config.s.viz = !Config.s.viz; }
        function style(name: string): void { if (["bars", "split", "dots", "wave", "radial"].includes(name)) Config.s.vizStyle = name; }
        function place(): void { if (Shell.placing) Shell.placing = false; else Shell.place(); }
    }
    IpcHandler {
        target: "notifs"
        function toggle(): void { Shell.toggle("notifs"); }
        function clear(): void { Notifs.clear(); }
        function unread(): int { return Notifs.unread; }
        function quiet(): void { Notifs.quiet(Notifs.dnd ? 0 : -1); }
        function count(): int { return Notifs.list.length; }
    }
}
