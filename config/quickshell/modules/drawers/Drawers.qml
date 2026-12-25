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
    Drawer {
        edge: "right"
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
    Drawer {
        id: osdDrawer
        edge: "right"
        open: osd.active && Config.s.osd && win.here && win.open !== "session" && win.open !== "notifs" && win.open !== "quick"
        content: Osd {}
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

    // sorot tepi atas untuk mengintip dashboard
    Item {
        id: strip
        x: Theme.barWidth + (win.width - Theme.barWidth - width) / 2
        width: 420
        height: Theme.frame
        HoverHandler { id: stripHover }
    }
    // the bottom right corner opens the switches and what came in
    Item { id: nookA; x: win.width - width; y: win.height - height; width: 150; height: Theme.frame; HoverHandler { id: nookAHover } }
    Item { id: nookB; x: win.width - width; y: win.height - height; width: Theme.frame; height: 150; HoverHandler { id: nookBHover } }
    readonly property bool called: nookAHover.hovered || nookBHover.hovered || quick.hovered
    onCalledChanged: linger.restart()
    Timer {
        id: linger
        interval: win.called ? 150 : 450
        onTriggered: {
            if (win.called && Config.s.peekQuick && Shell.open === "") Shell.show("quick", true, win.screen.name);
            else if (!win.called && Shell.peek && Shell.open === "quick" && win.here) Shell.close();
        }
    }
    readonly property bool wanted: stripHover.hovered || dash.hovered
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
