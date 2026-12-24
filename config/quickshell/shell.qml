//@ pragma UseQApplication
//@ pragma IconTheme Tela-circle-dark
// Ararya Shell: titik masuk
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.auth
import qs.modules.background
import qs.modules.cheatsheet
import qs.modules.dev
import qs.modules.disks
import qs.modules.drawers
import qs.modules.emulator
import qs.modules.monitor
import qs.modules.overview
import qs.modules.screenshot
import qs.modules.settings
import qs.modules.updates
import qs.modules.visualizer
import qs.modules.welcome

ShellRoot {
    readonly property var eq: Eq     // dinyalakan bersama shell
    readonly property var displays: Displays
    readonly property var clips: Clips
    readonly property var night: Night
    readonly property var updates: Updates
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Background { screen: perScreen.modelData }
            Visualizer { screen: perScreen.modelData }
            Exclusions { screen: perScreen.modelData }
            Drawers { screen: perScreen.modelData }
        }
    }
    Auth {}
    Cheatsheet {}
    Overview {}
    Switcher {}
    Screenshot {}
    LazyLoader { active: Shell.settings; Settings {} }
    LazyLoader { active: Shell.disks; DiskWindow {} }
    LazyLoader { active: Shell.updates; UpdateWindow {} }
    LazyLoader { active: Shell.monitoring; MonitorWindow {} }
    LazyLoader { active: Shell.dev; DevWindow {} }
    LazyLoader { active: Shell.emulator; EmuWindow {} }
    LazyLoader { active: Shell.welcome; Welcome {} }
    LazyLoader { active: Shell.placing; Placer {} }

    IpcHandler {
        target: "launcher"
        function toggle(): void { Shell.launcher(""); }
        function openMenu(): void { Shell.launcher(""); }
        function closeMenu(): void { if (Shell.open === "launcher") Shell.close(); }
    }
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { Shell.launcher(">wallpaper "); }
        function set(path: string): void { Wallpapers.apply(path); }
        function get(): string { return Wallpapers.current; }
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
    }
    IpcHandler {
        target: "session"
        function toggle(): void { Shell.toggle("session"); }
    }
    IpcHandler {
        target: "panel"
        function toggle(name: string): void { Shell.popout(name); }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { Shell.settings = !Shell.settings; }
        function page(n: int): void { Shell.settingsPage = Math.max(0, Math.min(12, n)); Shell.settings = true; }
        function hyprland(section: string): void { Shell.hyprSection = section; Shell.settingsPage = 9; Shell.settings = true; }
    }
    IpcHandler {
        target: "disks"
        function toggle(): void { Shell.disks = !Shell.disks; }
    }
    IpcHandler {
        target: "updates"
        function toggle(): void { Shell.updatesPage = 0; Shell.updates = !Shell.updates; }
        function restore(): void { Shell.updatesPage = 1; Shell.updates = true; }
        function count(): int { return Updates.count; }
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
        target: "emulator"
        function toggle(): void { Shell.emulator = !Shell.emulator; }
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
        function clear(): void { Notifs.clear(); }
        function count(): int { return Notifs.list.length; }
    }
}
