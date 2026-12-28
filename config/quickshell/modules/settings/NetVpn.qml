import QtQuick
import qs.modules.dialogs
import Quickshell
import qs.config
import qs.components
import qs.services

// VPN: files from a provider or an office, and signing in
Group {
    id: root
    property string said: ""
    property bool fine: true
    property bool wants: false            // the package for OpenVPN
    property string open: ""              // whose sign-in is shown
    property bool key: false              // it asks for the password of the key
    title: "VPN"
    FileDialog { id: ask; title: "A VPN file"; nameFilters: ["VPN files (*.conf *.ovpn)", "All files (*)"]; onAccepted: { root.said = ""; root.wants = false; Net.go("import", { path: decodeURIComponent(String(selectedFile)).replace("file://", "") }); } }
    Connections {
        target: Net
        function onVpn(v) { root.fine = v.ok; root.said = v.text; root.wants = !!v.plugin; if (v.added) root.open = v.added; }
        function onEnded(r) {
            if (!r.vpn) return;
            root.wants = false; root.fine = r.ok; root.said = r.ok ? r.ssid + " is connected" : r.why === "stopped" ? "" : r.text;
            if (r.ok) root.open = ""; else if (r.why === "login") { root.key = r.ask.includes("cert-pass"); root.open = r.uuid; }
        }
    }
    SetRow { title: "Add a VPN"; note: "A WireGuard or OpenVPN file from your provider or office"; Btn { icon: "add"; word: "Open file"; onClicked: ask.open() } }
    Repeater {
        model: ScriptModel { values: Net.saved.filter(s => s.type === "vpn").map(s => s.uuid) }
        Column {
            id: vpn
            required property string modelData
            readonly property var p: Net.profile(modelData)
            readonly property var t: p?.tunnel ?? null
            readonly property bool form: root.open === modelData && !(p?.on) && !(p?.busy) && ((t?.account ?? false) || root.key)
            property bool sure: false
            width: root.width
            SetRow {
                title: vpn.p?.name ?? ""
                note: vpn.p?.busy ? "Connecting, until the server answers..." : vpn.p?.on ? "Connected" : vpn.t?.kind === "wireguard" ? "WireGuard" : (vpn.t?.kind === "openvpn" ? "OpenVPN" : "VPN") + (vpn.t?.ask ? ", needs your name and password" : "")
                Btn { danger: vpn.sure; icon: "delete"; word: vpn.sure ? "Remove it?" : ""; onClicked: { if (vpn.sure) Net.go("forget", { uuid: vpn.modelData }); else { vpn.sure = true; calm.start(); } } }
                Btn { visible: vpn.t?.account ?? false; icon: "password"; word: ""; onClicked: { root.key = false; root.open = root.open === vpn.modelData ? "" : vpn.modelData; } }
                Toggle { anchors.verticalCenter: parent.verticalCenter; on: (vpn.p?.on || vpn.p?.busy) ?? false; onToggled: { root.said = ""; if (on) Net.go("down", { uuid: vpn.modelData }); else if (vpn.t?.ask) { root.key = false; root.open = vpn.modelData; } else Net.go("up", { uuid: vpn.modelData }); } }
            }
            Timer { id: calm; interval: 4000; onTriggered: vpn.sure = false }
            Loader {
                x: 18; width: root.width - 36
                active: vpn.form; visible: active
                sourceComponent: Row {
                    spacing: 8; bottomPadding: 12
                    function send() { const o = { uuid: vpn.modelData }; if (root.key) o.key = pass.text; else { o.user = who.text; o.password = pass.text; } if (pass.text) Net.go("login", o); }
                    Field { id: who; visible: !root.key; width: (parent.width - go.implicitWidth - 16) / 2; value: vpn.t?.user ?? ""; hint: "Name" }
                    Field { id: pass; width: root.key ? parent.width - go.implicitWidth - 8 : who.width; hint: root.key ? "Password of the key in the file" : "Password"; echoMode: TextInput.Password; onSent: parent.send() }
                    Btn { id: go; main: true; word: "Connect"; onClicked: parent.send() }
                }
            }
        }
    }
    Item {
        visible: root.said !== ""
        width: root.width; height: Math.max(tell.implicitHeight, 34) + 14
        Icon { x: 18; anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -4 } size: 18; text: root.fine ? "check_circle" : "error"; color: root.fine ? Theme.accent : Theme.critical }
        Label { id: tell; x: 46; width: parent.width - 64 - (get.visible ? get.implicitWidth + 12 : 0); anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -4 } wrapMode: Text.Wrap; text: root.wants && Net.state?.nixos ? "Add networkmanager-openvpn to networking.networkmanager.plugins in your NixOS configuration first" : root.wants && Net.state?.openvpn ? "OpenVPN is here now. Open the file again" : root.said }
        Btn { id: get; visible: root.wants && !Net.state?.nixos && !Net.state?.openvpn; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter; verticalCenterOffset: -4 } main: true; icon: "download"; word: "Install"; onClicked: Jobs.install("OpenVPN", ["networkmanager-openvpn"]) }
    }
}
