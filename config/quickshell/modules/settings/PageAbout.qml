import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.dialogs

Column {
    id: root
    property bool sure: false
    spacing: 18
    property string said: ""
    property string before: ""            // as it was before the reset
    function path(u) { return decodeURIComponent(String(u)).replace("file://", ""); }
    FileDialog { id: keep; title: "Where to keep your settings"; fileMode: FileDialog.SaveFile; defaultSuffix: "json"; currentFile: "file://" + Quickshell.env("HOME") + "/ararya-settings.json"; nameFilters: ["Settings (*.json)"]; onAccepted: { put.path = root.path(selectedFile); put.setText(Config.copy() + "\n"); } }
    FileDialog { id: back; title: "The file with your settings"; nameFilters: ["Settings (*.json)"]; onAccepted: { get.path = ""; get.path = root.path(selectedFile); } }
    FileView { id: put; preload: false; printErrors: false; onSaved: root.said = "Saved"; onSaveFailed: root.said = "It could not be saved there" }
    FileView { id: get; printErrors: false; onLoaded: { const old = Config.copy(); if (Config.take(text())) { root.before = old; root.said = "Your settings are back"; } else root.said = "That is not a file with settings of Ararya Shell"; } onLoadFailed: if (path) root.said = "It could not be read" }
    Group {
        Column {
            width: parent.width; spacing: 4; topPadding: 20; bottomPadding: 16
            Logo { anchors.horizontalCenter: parent.horizontalCenter; size: 50 }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Ararya Shell"; bold: true; font.pixelSize: Theme.px(24) }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Version " + Updates.version; color: Theme.variant }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Built with Quickshell for Hyprland"; color: Theme.dim }
        }
    }
    Group {
        SetRow { title: Updates.next ? `Version ${Updates.next} is out` : "What is new"; note: Updates.next ? "See what changed, and install it" : "The changes in every version"; Btn { icon: "auto_awesome"; word: "Open"; main: Updates.next !== ""; onClicked: { Shell.updatesPage = 3; Shell.updates = true; } } }
        SetRow { title: "Layout and animations"; note: "Derived from caelestia-shell"
            Label { text: "GPL-3.0"; color: Theme.variant } }
        SetRow {
            title: "Copy of your settings"; note: root.said || "Keep them in a file, or take them to another computer"
            Btn { icon: "save"; word: "Save"; onClicked: keep.open() }
            Btn { icon: "settings_backup_restore"; word: "Bring back"; onClicked: back.open() }
        }
        SetRow {
            title: "Reset to defaults"; note: root.before ? "Done. You can still take it back" : "Every setting in this app"
            Btn { visible: root.before !== ""; icon: "undo"; word: "Undo"; onClicked: { Config.take(root.before); root.before = ""; } }
            Rectangle {
                width: word.implicitWidth + 32; height: 34; radius: 17
                color: root.sure ? Theme.critical : Theme.surface
                Behavior on color { CAnim {} }
                Label { id: word; anchors.centerIn: parent; text: root.sure ? "Sure?" : "Reset"; color: root.sure ? Theme.base : Theme.text }
                StateLayer { onClicked: { if (root.sure) { root.before = Config.copy(); Config.reset(); } root.sure = !root.sure; } }
                Timer { running: root.sure; interval: 4000; onTriggered: root.sure = false }
            }
        }
    }
}
