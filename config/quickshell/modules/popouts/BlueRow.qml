import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.components

Row2 {
    id: root
    Anim on opacity { from: 0; to: 1; type: Anim.Effects }
    required property var modelData
    property bool wanted: false     // sambungkan begitu selesai dipasangkan
    readonly property bool changing: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
    icon: {
        const i = modelData.icon ?? "";
        if (/head|audio/.test(i)) return "headphones";
        if (/keyboard/.test(i)) return "keyboard";
        if (/mouse/.test(i)) return "mouse";
        if (/phone/.test(i)) return "smartphone";
        if (/gaming/.test(i)) return "stadia_controller";
        if (/computer/.test(i)) return "computer";
        return "bluetooth";
    }
    title: modelData.name
    note: changing ? (modelData.pairing ? "Pairing..." : "Waiting...")
        : (modelData.connected ? "Connected" + (modelData.batteryAvailable ? `, battery ${Math.round(modelData.battery * 100)}%` : "") : (modelData.paired ? "Saved" : "New"))
    selected: modelData.connected
    busy: changing
    end: modelData.connected ? "check" : ""
    onClicked: {
        if (changing) return;
        if (modelData.connected) modelData.disconnect();
        else if (modelData.paired) modelData.connect();
        else { wanted = true; modelData.pair(); }
    }
    Connections {
        target: root.modelData
        function onPairedChanged() {
            if (!root.modelData.paired || !root.wanted) return;
            root.wanted = false;
            root.modelData.trusted = true;
            root.modelData.connect();
        }
    }
}
