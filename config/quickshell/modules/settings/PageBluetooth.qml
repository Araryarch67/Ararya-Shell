import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.components
import qs.services
import qs.modules.popouts

Column {
    id: root
    spacing: 18
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property var all: Bluetooth.devices.values.filter(d => d.paired || (d.deviceName ?? "") !== "").sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    readonly property var mine: all.filter(d => d.paired)
    readonly property var fresh: all.filter(d => !d.paired)
    property string open: ""
    onOnChanged: if (on) search.restart()
    Component.onCompleted: if (on) search.start()
    Component.onDestruction: if (adapter?.discovering) adapter.discovering = false
    // looks for a while when the page opens, and stops to save the battery
    Timer { id: search; interval: 300; onTriggered: { if (root.adapter) root.adapter.discovering = true; rest.restart(); } }
    Timer { id: rest; interval: 60000; onTriggered: if (root.adapter) root.adapter.discovering = false }

    Group {
        SetRow { title: "Bluetooth"; note: root.adapter ? "" : "No adapter found. See Drivers"; Toggle { visible: !!root.adapter; on: root.on; onToggled: root.adapter.enabled = !root.on } }
        SetRow { visible: root.on; title: "Others can find this computer"; note: `As "${root.adapter?.name ?? ""}", for three minutes`; Toggle { on: root.adapter?.discoverable ?? false; onToggled: root.adapter.discoverable = !on } }
    }
    Group {
        visible: root.on
        title: "Your devices"
        Label { visible: root.mine.length === 0; leftPadding: 18; height: 44; verticalAlignment: Text.AlignVCenter; text: "None yet"; color: Theme.dim }
        Repeater {
            model: ScriptModel { values: root.mine }
            Column {
                id: dev
                required property var modelData
                property bool sure: false
                width: root.width
                Item {
                    width: root.width; height: 50
                    BlueRow { x: 6; y: 2; width: parent.width - 60; modelData: dev.modelData }
                    IconButton { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } icon: root.open === dev.modelData.address ? "expand_less" : "settings"; tone: Theme.variant; onClicked: root.open = root.open === dev.modelData.address ? "" : dev.modelData.address }
                }
                Loader {
                    width: root.width; active: root.open === dev.modelData.address; visible: active
                    sourceComponent: Column {
                        SetRow { title: "Name"; Field { width: 260; value: dev.modelData.name; onAccepted: t => dev.modelData.name = t.trim() || dev.modelData.deviceName } }
                        SetRow { title: "Connects by itself"; note: "Without asking, whenever it is near"; Toggle { on: dev.modelData.trusted; onToggled: dev.modelData.trusted = !on } }
                        SetRow { title: "Address"; note: dev.modelData.address; Btn { danger: dev.sure; icon: "delete"; word: dev.sure ? "Forget it?" : "Forget"; onClicked: { if (dev.sure) dev.modelData.forget(); else dev.sure = true; } } }
                    }
                }
            }
        }
    }
    Group {
        visible: root.on
        title: "New devices"
        SetRow {
            title: root.adapter?.discovering ? "Searching..." : "Search"; note: "Put headphones, a mouse or a controller in pairing mode first"
            Btn { main: !root.adapter?.discovering; icon: root.adapter?.discovering ? "close" : "search"; word: root.adapter?.discovering ? "Stop" : "Search"; onClicked: { if (root.adapter.discovering) root.adapter.discovering = false; else search.restart(); } }
        }
        Repeater { model: ScriptModel { values: root.fresh } Item { id: near; required property var modelData; width: root.width; height: 50; BlueRow { x: 6; y: 2; width: parent.width - 12; modelData: near.modelData } } }
    }
}
