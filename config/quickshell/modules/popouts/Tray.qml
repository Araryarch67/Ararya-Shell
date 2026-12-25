import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.services

// Every app that runs in the background: open it, use its menu, or keep it in the bar
Item {
    id: root
    width: 336
    implicitHeight: Math.min(col.implicitHeight, 560)
    property var item: null              // the app whose menu is open
    property var path: []                // submenus
    readonly property var apps: SystemTray.items.values
    onAppsChanged: if (item && !apps.includes(item)) back()
    function back() { if (path.length) path = path.slice(0, -1); else item = null; }
    function named(t) { return t.title || t.tooltipTitle || t.id || "App"; }
    function pin(id) { const all = [...Config.s.trayPins]; const i = all.indexOf(id); if (i >= 0) all.splice(i, 1); else all.unshift(id); Config.s.trayPins = all.slice(0, 12); }
    function use(t) { if (t.onlyMenu && t.hasMenu) { item = t; path = []; } else { t.activate(); Shell.close(); } }

    QsMenuOpener { id: menu; menu: root.path.length ? root.path[root.path.length - 1] : root.item?.menu ?? null }

    Flickable {
        anchors.fill: parent
        contentHeight: col.implicitHeight; clip: contentHeight > height; interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: root.width; spacing: 6
            Head {
                title: root.item ? (root.path.length ? root.path[root.path.length - 1].text : root.named(root.item)) : "Background apps"
                IconButton { visible: !!root.item; icon: "arrow_back"; onClicked: root.back() }
            }
            Label { visible: !root.item; width: parent.width; wrapMode: Text.Wrap; text: "The pin keeps an app in the bar. Three fit there."; color: Theme.dim; font.pixelSize: Theme.px(12); bottomPadding: 4 }
            Repeater {
                model: ScriptModel { values: root.item ? [] : [...root.apps] }
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool pinned: Config.s.trayPins.includes(modelData.id)
                    readonly property bool calls: modelData.status === Status.NeedsAttention
                    readonly property string about: modelData.tooltipDescription || (modelData.tooltipTitle !== root.named(modelData) ? modelData.tooltipTitle : "")
                    width: col.width; height: 56; radius: 18; color: Theme.card
                    Enter { of: row; order: row.index; dx: -24; dy: 0 }
                    StateLayer { radius: 18; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { if (m.button === Qt.RightButton && row.modelData.hasMenu) { root.path = []; root.item = row.modelData; } else root.use(row.modelData); } }
                    Rectangle {
                        id: chip
                        x: 9; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: 13; color: row.calls ? Theme.accent : Theme.surface
                        Image { anchors.centerIn: parent; width: 22; height: 22; sourceSize { width: 44; height: 44 } source: row.modelData.icon }
                    }
                    Column {
                        anchors { left: chip.right; leftMargin: 12; right: tools.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; elide: Text.ElideRight; text: root.named(row.modelData); font.pixelSize: Theme.px(14) }
                        Label { visible: text !== ""; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: row.calls ? "Wants your attention" : row.about; color: row.calls ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(11) }
                    }
                    Row {
                        id: tools
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        IconButton { icon: "push_pin"; size: 17; tone: row.pinned ? Theme.accent : Theme.dim; onClicked: root.pin(row.modelData.id) }
                        IconButton { visible: row.modelData.hasMenu; icon: "chevron_right"; size: 19; tone: Theme.variant; onClicked: { root.path = []; root.item = row.modelData; } }
                    }
                }
            }
            Repeater {
                model: root.item ? menu.children : null
                Item {
                    id: line
                    required property var modelData
                    readonly property bool gap: modelData.isSeparator
                    width: col.width; height: gap ? 9 : 40
                    Rectangle { visible: line.gap; anchors.centerIn: parent; width: parent.width - 24; height: 1; color: Theme.line }
                    Rectangle {
                        visible: !line.gap; anchors.fill: parent; radius: 14; color: Theme.card; opacity: line.modelData.enabled ? 1 : 0.45
                        Image { id: pic; visible: line.modelData.icon !== ""; x: 13; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; sourceSize { width: 36; height: 36 } source: line.modelData.icon }
                        Icon { id: tick; visible: !pic.visible && line.modelData.buttonType !== QsMenuButtonType.None; x: 13; anchors.verticalCenter: parent.verticalCenter; size: 18; color: line.modelData.checkState === Qt.Checked ? Theme.accent : Theme.dim; text: line.modelData.checkState === Qt.Checked ? "check_circle" : "radio_button_unchecked" }
                        Label { anchors { left: parent.left; leftMargin: pic.visible || tick.visible ? 41 : 15; right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; textFormat: Text.PlainText; text: line.modelData.text }
                        Icon { visible: line.modelData.hasChildren; anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter } text: "chevron_right"; size: 18; color: Theme.dim }
                        StateLayer { radius: 14; enabled: line.modelData.enabled; onClicked: { if (line.modelData.hasChildren) root.path = [...root.path, line.modelData]; else { line.modelData.triggered(); Shell.close(); } } }
                    }
                }
            }
        }
    }
}
