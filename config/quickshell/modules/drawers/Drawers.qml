import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services
import qs.modules.bar
import qs.modules.launcher
import qs.modules.clipboard
import qs.modules.dashboard
import qs.modules.session
import qs.modules.osd
import qs.modules.displays
import qs.modules.popouts
import qs.modules.notifs
import Quickshell.Hyprland

// Satu jendela selayar penuh: bingkai, bar, dan semua panel
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    readonly property bool here: Shell.monitor === screen?.name
    readonly property string open: here ? Shell.open : ""
    readonly property bool modal: open !== "" && !Shell.peek

    WlrLayershell.namespace: "ararya-shell"
    WlrLayershell.layer: modal ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: modal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // selama tidak ada panel terbuka, klik di area kerja diteruskan ke jendela di bawahnya
    mask: modal ? null : idle
    Region {
        id: idle
        item: barBox
        regions: [
            Region { item: strip },
            Region { item: nookA },
            Region { item: nookB },
            Region { item: nookC },
            Region { item: nookD },
            Region { item: side },
            Region { item: dim },
            Region { item: up },
            Region { item: spaces },
            Region { item: center.shown ? center.panel : null },
            Region { item: quick.shown ? quick.panel : null },
            Region { item: dash.shown ? dash.panel : null },
            Region { item: osdDrawer.shown ? osdDrawer.panel : null },
            Region { item: toasts.item?.shown ? toasts.item.panel : null }
        ]
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: win.open === "session" ? 0.4 : 0
        visible: opacity > 0
        Behavior on opacity { Anim { type: Anim.Effects; duration: 350 * Config.fade } }
    }
    MouseArea { anchors.fill: parent; enabled: win.modal; onClicked: Shell.close() }

    Drawer {
        id: dash
        edge: "top"
        open: win.open === "dashboard"
        content: Dashboard {}
    }
    Drawer {
        edge: "bottom"
        open: win.open === "launcher"
        content: Launcher {}
    }
    Drawer {
        edge: "bottom"
        open: win.open === "clipboard"
        content: Clipboard {}
    }
    Drawer {
        edge: "bottom"
        open: win.open === "displays"
        content: DisplayPanel {}
    }
    // sound and light; they stay when the power buttons come, and move over to their left
    Drawer {
        id: osdDrawer
        readonly property bool beside: win.open === "session"
        edge: "right"; quiet: true
        inset: Math.max(0, power.depth)
        open: beside || win.reached && win.open === "" || osd.active && Config.s.osd && win.here && win.open !== "notifs" && win.open !== "quick"
        onPulled: Shell.show(beside ? "quick" : "session", false, win.screen.name)
        content: Osd { reached: win.reached && !osdDrawer.beside; onPower: Shell.show("session", false, win.screen.name) }
    }
    Drawer {
        id: power
        edge: "right"
        onPulled: Shell.show("quick", false, win.screen.name)
        open: win.open === "session"
        content: Session {}
    }
    Drawer {
        id: center
        edge: "right"
        open: win.open === "notifs"
        content: Center { room: win.height - 120 }
    }
    Drawer {
        id: quick
        edge: "right"; low: true
        open: win.open === "quick"
        content: Quick { room: win.height - 90 }
    }
    Popout { wanted: Shell.popouts.includes(win.open) ? win.open : "" }
    OsdTrigger { id: osd; hold: osdDrawer.hovered }

    // notifikasi, hanya di monitor yang sedang dipakai
    Loader {
        id: toasts
        anchors.fill: parent
        active: Hyprland.focusedMonitor?.name === win.screen?.name
        sourceComponent: Toasts { allowed: !dash.shown && !center.shown && !quick.shown }
    }

    // ---- bingkai
    Rectangle { id: barBox; width: Theme.barWidth; height: parent.height; color: Theme.base }
    Rectangle { x: Theme.barWidth; width: parent.width; height: Theme.frame; color: Theme.base }
    Rectangle { x: Theme.barWidth; y: parent.height - height; width: parent.width; height: Theme.frame; color: Theme.base }
    Rectangle { x: parent.width - width; width: Theme.frame; height: parent.height; color: Theme.base }
    Corner { x: Theme.barWidth; y: Theme.frame }
    Corner { x: win.width - Theme.frame - size; y: Theme.frame; rotation: 90 }
    Corner { x: win.width - Theme.frame - size; y: win.height - Theme.frame - size; rotation: 180 }
    Corner { x: Theme.barWidth; y: win.height - Theme.frame - size; rotation: 270 }

    Bar { anchors.fill: barBox; window: win }

    // ---- the edges of the screen: hover, scroll, or drag into the screen
    readonly property real span: width - Theme.barWidth
    function here_(name) { Shell.show(name, false, screen.name); }
    // top, middle: the dashboard
    Edge { id: strip; x: Theme.barWidth + (win.span - width) / 2; width: 420; height: Theme.frame; turned: true; onDragged: win.here_("dashboard") }
    // top, left of it: scroll to another workspace
    Edge { id: spaces; x: Theme.barWidth; width: strip.x - x - 10; height: Theme.frame; onScrolled: s => Hyprland.dispatch(`hl.dsp.focus({ workspace = "r${s > 0 ? "-1" : "+1"}" })`) }
    // bottom, middle: drag or scroll up for the launcher
    Edge { id: up; x: Theme.barWidth + (win.span - width) / 2; y: win.height - height; width: Math.min(420, win.span * 0.3); height: Theme.frame; onDragged: Shell.launcher(""); onScrolled: s => { if (s > 0 && Shell.open === "") Shell.launcher(""); } }
    // top right corner: what came in
    Edge { id: nookC; x: win.width - width; width: 260; height: Theme.frame; turned: true; onDragged: win.here_("notifs") }
    Edge { id: nookD; x: win.width - width; width: Theme.frame; height: 150; upright: true; onDragged: win.here_("notifs") }
    // right, middle: sound and light on hover, power when you pull, the switches when you pull again
    Edge { id: side; x: win.width - width; y: (win.height - height) / 2; width: Theme.frame; height: Math.min(440, win.height * 0.46); upright: true; onDragged: win.here_("session"); onScrolled: s => Sys.changeVolume(s) }
    // right, above that: scroll for the brightness
    Edge { id: dim; x: win.width - width; y: nookD.height; width: Theme.frame; height: Math.max(0, side.y - y); upright: true; onDragged: win.here_("session"); onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05) }
    // the lower right, both edges: the switches
    Edge { id: nookA; x: win.width - width; y: win.height - height; width: Math.max(150, win.width - up.x - up.width - 30); height: Theme.frame; onDragged: win.here_("quick") }
    Edge { id: nookB; x: win.width - width; y: side.y + side.height; width: Theme.frame; height: win.height - y; upright: true; onDragged: win.here_("quick") }

    property bool reached: false
    readonly property bool reaching: side.hovered || dim.hovered || reached && osdDrawer.hovered
    onReachingChanged: stay.restart()
    Timer { id: stay; interval: win.reaching ? 160 : 450; onTriggered: win.reached = win.reaching && Config.s.peekSide }
    readonly property bool noted: nookC.hovered || nookD.hovered || center.hovered
    onNotedChanged: listen.restart()
    Timer {
        id: listen
        interval: win.noted ? 200 : 450
        onTriggered: {
            if (win.noted && Config.s.peekNotes && Shell.open === "") Shell.show("notifs", true, win.screen.name);
            else if (!win.noted && Shell.peek && Shell.open === "notifs" && win.here) Shell.close();
        }
    }
    readonly property bool called: nookA.hovered || nookB.hovered || quick.hovered
    onCalledChanged: linger.restart()
    Timer {
        id: linger
        interval: win.called ? 150 : 450
        onTriggered: {
            if (win.called && Config.s.peekQuick && Shell.open === "") Shell.show("quick", true, win.screen.name);
            else if (!win.called && Shell.peek && Shell.open === "quick" && win.here) Shell.close();
        }
    }
    readonly property bool wanted: strip.hovered || dash.hovered
    onWantedChanged: wait.restart()
    Timer {
        id: wait
        interval: win.wanted ? 150 : 350
        onTriggered: {
            if (win.wanted && Config.s.peek && Shell.open === "") Shell.show("dashboard", true, win.screen.name);
            else if (!win.wanted && Shell.peek && Shell.open === "dashboard" && win.here) Shell.close();
        }
    }
}
