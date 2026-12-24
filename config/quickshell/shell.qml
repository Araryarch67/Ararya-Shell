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
import qs.modules.disks
import qs.modules.drawers
import qs.modules.overview
import qs.modules.screenshot
import qs.modules.settings
import qs.modules.visualizer

ShellRoot {
    readonly property var eq: Eq     // dinyalakan bersama shell
    readonly property var displays: Displays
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
