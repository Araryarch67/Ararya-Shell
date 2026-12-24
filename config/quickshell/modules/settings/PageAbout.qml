import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    id: root
    property bool sure: false
    spacing: 18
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
        SetRow { title: "Settings file"; note: "~/.config/quickshell/settings.json" }
        SetRow {
            title: "Reset to defaults"; note: "Every setting in this app"
            Rectangle {
                width: word.implicitWidth + 32; height: 34; radius: 17
                color: root.sure ? Theme.critical : Theme.surface
                Behavior on color { CAnim {} }
                Label { id: word; anchors.centerIn: parent; text: root.sure ? "Sure?" : "Reset"; color: root.sure ? Theme.base : Theme.text }
                StateLayer { onClicked: { if (root.sure) Config.reset(); root.sure = !root.sure; } }
                Timer { running: root.sure; interval: 4000; onTriggered: root.sure = false }
            }
        }
    }
}
