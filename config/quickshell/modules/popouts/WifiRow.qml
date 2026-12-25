import QtQuick
import Quickshell.Networking
import qs.config
import qs.components
import qs.services

// Satu jaringan Wi-Fi. Kolom password muncul bila jaringannya belum dikenal.
Column {
    id: root
    Anim on opacity { from: 0; to: 1; type: Anim.Effects }
    required property var modelData
    property bool asking: false
    onAskingChanged: if (asking) Shell.peek = false       // typing needs the keyboard, so the panel stays
    property string problem: ""
    readonly property int sec: modelData.security
    readonly property bool free: sec === WifiSecurityType.Open || sec === WifiSecurityType.Owe
    readonly property bool psk: [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(sec)
    readonly property int bars: Math.round((modelData.signalStrength > 1 ? modelData.signalStrength / 100 : modelData.signalStrength) * 4)

    function send() {
        if (pass.text.length < 8) { problem = "Password needs at least 8 characters"; return; }
        problem = "";
        modelData.connectWithPsk(pass.text);
        pass.text = "";
        asking = false;
    }
    Connections {
        target: root.modelData
        function onConnectionFailed(reason) {
            root.problem = "Could not connect";
            if (root.psk && (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout)) {
                root.problem = "Wrong password, try again";
                root.asking = true;
            }
        }
    }
    Row2 {
        width: root.width
        icon: ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][Math.max(0, Math.min(4, root.bars))]
        title: root.modelData.name
        note: root.problem !== "" ? root.problem : (root.modelData.connected ? "Connected, click to disconnect" : (root.modelData.stateChanging ? "Connecting..." : (root.modelData.known ? "Saved" : "")))
        selected: root.modelData.connected
        busy: root.modelData.stateChanging
        end: root.free ? "" : "lock"
        onClicked: {
            root.problem = "";
            if (root.modelData.connected) root.modelData.disconnect();
            else if (root.modelData.known || root.free) root.modelData.connect();
            else if (root.psk) root.asking = !root.asking;
            else Shell.setUp("network");
        }
    }
    Item {
        width: root.width
        height: root.asking ? 48 : 0
        clip: true
        Behavior on height { Anim {} }
        Rectangle {
            x: 4; y: 4; width: parent.width - 8; height: 38; radius: 19
            color: Theme.card
            Label { x: 16; anchors.verticalCenter: parent.verticalCenter; visible: pass.text === ""; text: "Password"; color: Theme.dim }
            TextInput {
                readonly property bool navStop: true
                id: pass
                anchors { left: parent.left; leftMargin: 16; right: go.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                clip: true
                echoMode: TextInput.Password
                color: Theme.text
                selectionColor: Theme.accent
                font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
                focus: root.asking
                enabled: root.asking
                onEnabledChanged: if (enabled) forceActiveFocus()
                onAccepted: root.send()
            }
            IconButton { id: go; anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter } icon: "arrow_forward"; color: Theme.accent; tone: Theme.accentText; onClicked: root.send() }
        }
    }
}
