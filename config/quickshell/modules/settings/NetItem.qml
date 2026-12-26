import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// One Wi-Fi network: a click connects, or opens what it needs. Saved ones have their settings here too.
Column {
    id: root
    required property string ssid
    readonly property var net: Net.net(ssid)
    readonly property string uuid: net?.uuid || (Net.saved.find(s => s.type === "wifi" && s.ssid === ssid && !s.hotspot)?.uuid ?? "")
    readonly property var profile: Net.profile(uuid)
    readonly property string sec: net?.sec ?? profile?.sec ?? "open"
    readonly property bool eap: sec.startsWith("eap")
    readonly property bool busy: Net.trying === ssid || (net?.busy ?? false)
    readonly property bool on: net?.on ?? false
    property string open: ""              // password, eap, info
    property var fail: null
    width: parent?.width ?? 0
    function start() {
        fail = null;
        if (busy) { Net.go("down", { uuid }); return; }
        if (on) { open = open === "info" ? "" : "info"; return; }
        if (!net) { open = open === "info" ? "" : "info"; return; }
        if (bare) { open = open ? "" : "bare"; return; }
        if (uuid) { Net.result = null; Net.go("up", { uuid, ssid }); return; }
        if (sec === "owe") Net.connectTo({ ssid, sec });
        else open = open ? "" : eap ? "eap" : "password";
    }
    // no password at all: say so once. If it had one before, this may be somebody else's copy of it
    readonly property bool fake: uuid !== "" && !!net && ["open", "wep"].includes(sec) && !["open", "wep", "owe", ""].includes(profile?.sec ?? "")
    readonly property bool bare: fake || uuid === "" && sec === "open"
    function send() {
        const p = pass.item.text;
        if (sec !== "wep" && p.length < 8) { fail = { text: "The password has at least 8 characters" }; return; }
        fail = null;
        Net.connectTo({ ssid, sec, uuid, password: p });
    }
    Connections {
        target: Net
        function onEnded(r) {
            if (r.ssid !== root.ssid) return;
            if (r.ok) { root.open = ""; root.fail = null; return; }
            if (r.why === "stopped") return;
            root.fail = r;
            if (r.why === "password" || r.eap) root.open = root.eap ? "eap" : "password";
        }
    }
    Item {
        width: root.width; height: 54
        Rectangle {
            anchors { fill: parent; leftMargin: 6; rightMargin: 6 } radius: 16
            color: root.on ? Theme.selected : "transparent"
            Behavior on color { CAnim {} }
            StateLayer { onClicked: root.start() }
        }
        readonly property color fg: root.on ? Theme.selectedText : Theme.text
        Icon { id: ico; x: 20; anchors.verticalCenter: parent.verticalCenter; text: root.net ? Net.bars(root.net.strength) : "signal_wifi_off"; size: 21; color: root.on ? parent.fg : Theme.variant }
        Column {
            anchors { left: ico.right; leftMargin: 14; right: ends.left; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 1
            Label { width: parent.width; elide: Text.ElideRight; text: root.ssid; color: parent.parent.fg; font.pixelSize: Theme.px(14); bold: root.on }
            Label {
                width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.px(12)
                color: root.fail ? Theme.critical : root.on ? parent.parent.fg : Theme.dim
                text: root.busy ? "Connecting... click to stop" : root.fail ? root.fail.text : [root.on ? "Connected" : root.uuid ? "Saved" : "", Net.sec(root.sec), root.net ? root.net.bands.map(b => b === 2 ? "2.4 GHz" : b + " GHz").join(" and ") : "Not in range"].filter(x => x).join(", ")
            }
        }
        Row {
            id: ends
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 4
            Icon { visible: root.busy; anchors.verticalCenter: parent.verticalCenter; text: "progress_activity"; size: 19; color: Theme.accent; RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
            Icon { visible: !root.busy && !["open", "owe"].includes(root.sec); anchors.verticalCenter: parent.verticalCenter; text: root.eap ? "school" : "lock"; size: 17; color: root.on ? Theme.selectedText : Theme.dim }
            IconButton { visible: root.uuid !== ""; icon: root.open === "info" ? "expand_less" : "settings"; tone: root.on ? Theme.selectedText : Theme.variant; onClicked: root.open = root.open === "info" ? "" : "info" }
        }
    }
    Loader {
        x: 20; width: root.width - 40
        active: root.open === "bare"; visible: active
        sourceComponent: Item {
            height: Math.max(say.implicitHeight, 34) + 18
            Label { id: say; width: parent.width - 240; wrapMode: Text.Wrap; font.pixelSize: Theme.px(12); color: root.fake ? Theme.critical : Theme.variant
                text: root.fake ? "This network had a password before and has none now. It may be a copy that somebody set up to read along" : "It has no password, so others nearby can see which websites you open. Avoid banking here, or use a VPN" }
            Row { anchors.right: parent.right; spacing: 8; Btn { word: "Cancel"; onClicked: root.open = "" } Btn { main: !root.fake; danger: root.fake; word: "Connect"; onClicked: { root.open = ""; Net.connectTo({ ssid: root.ssid, sec: root.sec }); } } }
        }
    }
    Loader {
        id: pass
        x: 20; width: root.width - 40
        active: root.open === "password"; visible: active
        sourceComponent: Item {
            property alias text: field.text
            height: 48
            Field {
                id: field
                width: parent.width - 220; hint: "Password"; echoMode: eye.on ? TextInput.Normal : TextInput.Password; onSent: root.send(); Component.onCompleted: take()
                IconButton { id: eye; property bool on: false; anchors { right: parent.right; rightMargin: 2 } y: 1; icon: on ? "visibility_off" : "visibility"; tone: Theme.variant; onClicked: on = !on }
            }
            Row { anchors.right: parent.right; spacing: 8; Btn { word: "Cancel"; onClicked: { root.open = ""; root.fail = null; } } Btn { main: true; word: "Connect"; onClicked: root.send() } }
        }
    }
    Loader {
        x: 20; width: root.width - 40
        active: root.open === "eap"; visible: active
        sourceComponent: Column {
            bottomPadding: 14; spacing: 10
            // a wrong certificate check looks just like a wrong password from here
            Label { visible: !!root.fail?.eap && !!root.fail?.checked; width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "If the account and the password are right, ask the campus for its certificate file (.eap-config) and open it with \"Campus file\" below. That sets everything by itself." }
            EapForm { ssid: root.ssid; sec: root.sec; uuid: root.uuid; onCancel: { root.open = ""; root.fail = null; } onSend: o => { root.fail = null; Net.connectTo(o); } }
        }
    }
    Loader { width: root.width; active: root.open === "info" && !!root.profile; visible: active; sourceComponent: NetInfo { uuid: root.uuid; onAgain: root.open = root.eap ? "eap" : "password" } }
}
