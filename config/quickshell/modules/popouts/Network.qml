import QtQuick
import Quickshell
import Quickshell.Networking
import qs.config
import qs.components
import qs.services

Column {
    id: root
    width: 340
    spacing: 6
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.filter(d => d.type === DeviceType.Wired && d.connected)
    readonly property var nets: (wifi?.networks.values ?? []).filter(n => n.name !== "")
        .sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength)

    // memindai hanya selama panel ini terbuka
    Binding { target: root.wifi; property: "scannerEnabled"; value: true; when: !!root.wifi && Networking.wifiEnabled; restoreMode: Binding.RestoreBindingOrValue }

    Head {
        title: "Internet"
        IconButton { icon: "tune"; onClicked: { Shell.close(); Quickshell.execDetached(["nm-connection-editor"]); } }
        Toggle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!root.wifi
            enabled: Networking.wifiHardwareEnabled
            on: Networking.wifiEnabled
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    }
    Repeater {
        model: ScriptModel { values: root.wired }
        Row2 {
            required property var modelData
            width: root.width
            icon: "lan"; title: "Ethernet"
            note: modelData.linkSpeed > 0 ? `${modelData.name}, ${modelData.linkSpeed} Mb/s` : modelData.name
            selected: true; end: "check"
        }
    }
    Section { visible: !!root.wifi; text: Networking.wifiEnabled ? "Wi-Fi" : "Wi-Fi off" }
    Label { visible: !!root.wifi && Networking.wifiEnabled && root.nets.length === 0; text: "Searching for networks..."; color: Theme.dim; height: 40; verticalAlignment: Text.AlignVCenter }
    ListView {
        width: root.width
        height: Math.min(contentHeight, 340)
        visible: Networking.wifiEnabled && count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.nets }
        move: Transition { Anim { property: "y" } }
        displaced: Transition { Anim { property: "y" } }
        delegate: WifiRow { width: ListView.view?.width ?? 0 }
    }
}
