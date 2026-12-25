import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.components
import qs.services

Column {
    id: root
    width: 340
    spacing: 6
    readonly property var adapter: Bluetooth.defaultAdapter
    // perangkat tanpa nama hanya punya alamat, jadi disembunyikan kecuali sudah dipasangkan
    readonly property var devices: Bluetooth.devices.values.filter(d => d.paired || (d.deviceName ?? "") !== "")
        .sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))
    Component.onDestruction: if (adapter?.discovering) adapter.discovering = false

    Head {
        title: "Bluetooth"
        IconButton {
            visible: root.adapter?.enabled ?? false
            icon: "search"
            tone: root.adapter?.discovering ? Theme.accent : Theme.text
            onClicked: root.adapter.discovering = !root.adapter.discovering
        }
        IconButton { icon: "tune"; onClicked: Shell.setUp("bluetooth") }
        Toggle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!root.adapter
            on: root.adapter?.enabled ?? false
            onToggled: root.adapter.enabled = !root.adapter.enabled
        }
    }
    Label {
        height: 40; verticalAlignment: Text.AlignVCenter
        visible: !list.visible
        color: Theme.dim
        text: !root.adapter ? "No Bluetooth adapter" : (!root.adapter.enabled ? "Bluetooth off" : (root.adapter.discovering ? "Searching for devices..." : "Click the magnifier to search"))
    }
    ListView {
        id: list
        width: root.width
        height: Math.min(contentHeight, 340)
        visible: (root.adapter?.enabled ?? false) && count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.devices }
        move: Transition { Anim { property: "y" } }
        displaced: Transition { Anim { property: "y" } }
        delegate: BlueRow { width: ListView.view?.width ?? 0 }
    }
}
