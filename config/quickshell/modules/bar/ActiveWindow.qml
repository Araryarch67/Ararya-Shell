import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Ikon dan judul jendela aktif, dibaca dari atas ke bawah
Item {
    id: root
    property real maxHeight: 400
    readonly property var win: (Hyprland.focusedWorkspace?.toplevels.values.length ?? 0) > 0 ? ToplevelManager.activeToplevel : null
    readonly property string title: win?.title || "Desktop"
    readonly property string glyph: {
        const id = (win?.appId ?? "").toLowerCase();
        if (!win) return "desktop_windows";
        if (/firefox|chrom|helium|zen|brave/.test(id)) return "language";
        if (/kitty|foot|alacritty|term|konsole/.test(id)) return "terminal";
        if (/code|zed|nvim|claude/.test(id)) return "code";
        if (/dolphin|nautilus|thunar/.test(id)) return "folder";
        if (/spotify|music/.test(id)) return "music_note";
        if (/mpv|vlc/.test(id)) return "play_arrow";
        if (/discord|telegram|signal|vesktop/.test(id)) return "chat";
        return "web_asset";
    }
    implicitWidth: Theme.barInner
    implicitHeight: 24 + 8 + (one.current ? one : two).length

    Rectangle {
        anchors { fill: parent; topMargin: -8; bottomMargin: -10 }
        radius: width / 2
        color: Shell.open === "window" ? Theme.selected : "transparent"
        Behavior on color { CAnim {} }
        StateLayer { tint: Theme.accent; onClicked: Shell.popout("window", root.mapToItem(null, 0, root.height / 2).y) }
    }
    Icon { id: icon; anchors.horizontalCenter: parent.horizontalCenter; height: 24; text: root.glyph; color: Theme.accent }

    component Title: Label {
        id: t
        property bool current: false
        readonly property real length: Math.min(implicitWidth, root.maxHeight - 32)
        width: length
        elide: Text.ElideRight
        color: Theme.accent
        font.pixelSize: Theme.px(13)
        opacity: current ? 1 : 0
        x: root.width / 2 + height / 2
        y: 32
        transformOrigin: Item.TopLeft
        rotation: 90
        Behavior on opacity { Anim { type: Anim.Effects } }
    }
    Title { id: one; current: true }
    Title { id: two }
    onTitleChanged: {
        const next = one.current ? two : one;
        next.text = title;
        one.current = next === one;
        two.current = next === two;
    }
    Component.onCompleted: one.text = title
}
