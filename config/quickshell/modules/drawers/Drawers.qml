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
    readonly property bool notes: open === "notifs"
    readonly property bool modal: open !== "" && !Shell.peek

    WlrLayershell.namespace: "ararya-shell"
    // Hyprland lets go of a drag when the window changes its layer, so that waits until you do.
    // It does the same when the pointer leaves the mask, so there is none during a drag
    readonly property bool dragging: [side, dim, nookA, nookB, nookC, nookD, up, strip, osdDrawer, power, center, quick, dash, pop].some(x => x.grabbed)
    property bool raised: false
    function raise() { if (!dragging) raised = modal; }
    onModalChanged: raise()
    onDraggingChanged: raise()
    WlrLayershell.layer: raised ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: raised ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // selama tidak ada panel terbuka, klik di area kerja diteruskan ke jendela di bawahnya
    mask: raised || dragging ? null : idle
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
            Region { item: pop.shown ? pop.panel : null },
            Region { item: dash.shown ? dash.panel : null },
            Region { item: power.shown ? power.panel : null },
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
        brisk: true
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
    // sound and light; they stay when the power buttons or the notifications come, and move over to their left
    Drawer {
        id: osdDrawer
        edge: "right"; quiet: true
        inset: Math.max(0, power.depth) + Math.max(0, center.depth)
        away: power.away
        open: power.open || win.reached && win.open === "" || osd.active && Config.s.osd && win.here && win.open !== "quick"
        onPulled: Shell.show(power.open ? "notifs" : "session", false, win.screen.name)
        onHeld: win.all()
        content: Osd {}
    }
    Drawer {
        id: power
        edge: "right"
        onPulled: Shell.show("notifs", false, win.screen.name)
        onHeld: win.all()
        open: win.open === "session" || win.notes && Config.s.sideKeys
        quiet: win.notes
        inset: Math.max(0, center.depth)
        away: win.notes ? () => Config.s.sideKeys = false : null
        content: Session { quiet: power.quiet }
    }
    // the sidebar with what came in, as high as the screen
    Drawer {
        id: center
        edge: "right"; tall: true
        open: win.notes
        onPulled: Config.s.sideKeys = true
        content: Center { room: win.height - Theme.edgeT - Theme.edgeB - 2 * Theme.padding }
    }
    Drawer {
        id: quick
        edge: "right"; low: true
        open: win.open === "quick"
        content: Quick {}
    }
    Popout { id: pop; onHeldChanged: Shell.inside = held; wanted: Shell.popouts.includes(win.open) ? win.open : "" }
    OsdTrigger { id: osd; hold: osdDrawer.hovered }

    // notifikasi, hanya di monitor yang sedang dipakai
    Loader {
        id: toasts
        anchors.fill: parent
        active: Hyprland.focusedMonitor?.name === win.screen?.name
        sourceComponent: Toasts { allowed: !dash.shown && !center.shown && !(pop.shown && (Theme.bar === "top" || Theme.bar === "right" && pop.panel.y < 260)) }
    }

    // ---- bingkai
    Item { id: barBox; x: Theme.bar === "right" ? win.width - width : 0; y: Theme.bar === "bottom" ? win.height - height : 0; width: Theme.flat ? win.width : Theme.barWidth; height: Theme.flat ? Theme.barWidth : win.height }
    Rectangle { width: Theme.edgeL; height: parent.height; color: Theme.base }
    Rectangle { x: parent.width - width; width: Theme.edgeR; height: parent.height; color: Theme.base }
    Rectangle { width: parent.width; height: Theme.edgeT; color: Theme.base }
    Rectangle { y: parent.height - height; width: parent.width; height: Theme.edgeB; color: Theme.base }
    Corner { x: Theme.edgeL; y: Theme.edgeT }
    Corner { x: win.width - Theme.edgeR - size; y: Theme.edgeT; rotation: 90 }
    Corner { x: win.width - Theme.edgeR - size; y: win.height - Theme.edgeB - size; rotation: 180 }
    Corner { x: Theme.edgeL; y: win.height - Theme.edgeB - size; rotation: 270 }

    Bar { anchors.fill: barBox; window: win }

    // ---- the edges of the screen: hover, scroll, or drag into the screen
    // where the bar is there are none: its buttons do the same, and a strip would be in their way
    readonly property int topH: Theme.bar === "top" ? 0 : Theme.frame
    readonly property int footH: Theme.bar === "bottom" ? 0 : Theme.frame
    readonly property int sideW: Theme.bar === "right" ? 0 : Theme.frame
    readonly property real endX: Theme.bar === "right" ? width - Theme.barWidth : width
    readonly property real startY: Theme.bar === "top" ? Theme.barWidth : 0
    readonly property real endY: Theme.bar === "bottom" ? height - Theme.barWidth : height
    readonly property real span: width - Theme.edgeL - Theme.edgeR
    function here_(name) { Shell.show(name, false, screen.name); }
    // the right edge: every pull brings the next one, power, then the notifications
    // one long pull brings all of them
    function all() { Config.s.sideKeys = true; here_("notifs"); }
    function pull(first) { if (notes) Config.s.sideKeys = true; else here_(open === "session" ? "notifs" : first); }
    // top, middle: the dashboard
    Edge { id: strip; x: Theme.edgeL + (win.span - width) / 2; width: 420; height: win.topH; turned: true; onDragged: win.here_("dashboard") }
    // top, left of it: scroll to another workspace
    Edge { id: spaces; x: Theme.edgeL; width: strip.x - x - 10; height: win.topH; onScrolled: s => Hyprland.dispatch(`hl.dsp.focus({ workspace = "r${s > 0 ? "-1" : "+1"}" })`) }
    // bottom, middle: drag or scroll up for the launcher
    Edge { id: up; x: Theme.edgeL + (win.span - width) / 2; y: win.height - height; width: Math.min(420, win.span * 0.3); height: win.footH; onDragged: Shell.launcher(""); onScrolled: s => { if (s > 0 && Shell.open === "") Shell.launcher(""); } }
    // top right corner: drag for what came in
    Edge { id: nookC; x: win.endX - width; width: 260; height: win.topH; turned: true; onDragged: win.here_("notifs") }
    Edge { id: nookD; x: win.width - width; y: win.startY; width: win.sideW; height: 150; upright: true; onDragged: win.pull("notifs") }
    // right, middle: sound and light on hover, power when you pull, the notifications when you pull again
    Edge { id: side; x: win.width - width; y: (win.height - height) / 2; width: win.sideW; height: Math.min(440, win.height * 0.46); upright: true; onDragged: win.pull("session"); onHeld: win.all(); onScrolled: s => { if (!win.modal) Sys.changeVolume(s); } }
    // right, above that: scroll for the brightness
    Edge { id: dim; x: win.width - width; y: nookD.y + nookD.height; width: win.sideW; height: Math.max(0, side.y - y); upright: true; onDragged: win.pull("session"); onHeld: win.all(); onScrolled: s => { if (!win.modal) Sys.setLight(Sys.light / 100 + s * 0.05); } }
    // the lower right, both edges: the switches
    Edge { id: nookA; x: win.endX - width; y: win.height - height; width: Math.max(150, win.endX - up.x - up.width - 30); height: win.footH; onDragged: win.here_("quick") }
    Edge { id: nookB; x: win.width - width; y: side.y + side.height; width: win.sideW; height: win.endY - y; upright: true; onDragged: win.pull("quick") }

    property bool reached: false
    readonly property bool reaching: side.hovered || dim.hovered || reached && osdDrawer.hovered
    onReachingChanged: stay.restart()
    Timer { id: stay; interval: win.reaching ? 160 : 450; onTriggered: win.reached = win.reaching && Config.s.peekSide }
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
