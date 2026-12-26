import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// What a saved network remembers: address, DNS, privacy, password
Column {
    id: root
    property string uuid
    signal again()                        // sign in anew
    readonly property var p: Net.profile(uuid)
    readonly property bool wifi: p?.type === "wifi"
    readonly property var live: !p?.on ? null : wifi ? Net.state.wifi : Net.state.wired.find(w => w.uuid === uuid) ?? null
    readonly property string secret: Net.secrets[uuid] ?? ""
    property bool sure: false
    property bool code: false
    property string ip: p?.ip ?? "auto"
    readonly property var fast: [{ name: "Automatic", value: "" }, { name: "Cloudflare", value: "1.1.1.1 1.0.0.1" }, { name: "Google", value: "8.8.8.8 8.8.4.4" }, { name: "Quad9", value: "9.9.9.9 149.112.112.112" }, { name: "AdGuard", value: "94.140.14.14 94.140.15.15" }]
    width: parent?.width ?? 0
    function put(o) { Net.go("change", Object.assign({ uuid }, o)); }
    function address() { return { ip, address: addr.text, gateway: gate.text, dns: dns.text.split(/[\s,;]+/).filter(x => x) }; }
    Component.onDestruction: Net.secrets = {}
    component Fact: Row {
        property string word
        property string value
        visible: value !== ""; x: 20; width: root.width - 40; height: 26
        Label { width: 130; text: parent.word; color: Theme.dim }
        Label { width: parent.width - 130; elide: Text.ElideRight; text: parent.value; font.family: Theme.iconFont }
    }
    Fact { word: "Address"; value: root.live?.address.join(", ") ?? "" }
    Fact { word: "Router"; value: root.live?.gateway ?? "" }
    Fact { word: "DNS"; value: root.live?.dns.join(", ") ?? "" }
    Fact { word: "Speed"; value: root.live ? root.live.speed + " Mb/s" + (root.live.freq ? ", " + root.live.freq + " MHz" : "") : "" }
    Fact { word: "Account"; value: root.p?.eap?.identity ?? "" }
    SetRow { title: "Connect by itself"; Toggle { on: root.p?.auto ?? false; onToggled: root.put({ auto: !root.p.auto }) } }
    SetRow { visible: root.wifi; title: "Prefer this one"; note: "When several saved networks are in range"; Toggle { on: (root.p?.priority ?? 0) > 0; onToggled: root.put({ priority: root.p.priority > 0 ? 0 : 10 }) } }
    SetRow { title: "Limited data"; note: "Updates and backups hold back"; Toggle { on: root.p?.metered === 1 || root.p?.metered === 3; onToggled: root.put({ metered: on ? 2 : 1 }) } }
    PickRow { title: "Address of this computer (MAC)"; value: root.p?.mac ?? ""; options: [{ name: "Standard", value: "" }, { name: "Real", value: "permanent" }, { name: "Own one for this network", value: "stable" }, { name: "New every time", value: "random" }]; onPicked: v => root.put({ mac: v }) }
    PickRow { title: "IP address"; value: root.ip; options: [{ name: "Automatic", value: "auto" }, { name: "By hand", value: "manual" }]; onPicked: v => { root.ip = v; if (v === "auto") root.put(root.address()); } }
    Row {
        visible: root.ip === "manual"; x: 18; spacing: 8; bottomPadding: 8
        Field { id: addr; width: 210; value: root.p?.address ?? ""; hint: "192.168.1.20/24" }
        Field { id: gate; width: 180; value: root.p?.gateway ?? ""; hint: "Router, 192.168.1.1" }
        Btn { main: true; word: "Apply"; onClicked: root.put(root.address()) }
    }
    PickRow { title: "DNS, finds the addresses of websites"; value: (root.p?.dns ?? []).join(" "); options: root.fast; onPicked: v => { dns.text = v; root.put(root.address()); } }
    Row {
        x: 18; spacing: 8; bottomPadding: 10
        Field { id: dns; width: 398; value: (root.p?.dns ?? []).join(" "); hint: "Or your own, like 1.1.1.1 9.9.9.9" }
        Btn { word: "Apply"; onClicked: root.put(root.address()) }
    }
    SetRow {
        visible: root.wifi && !["open", "owe"].includes(root.p?.sec ?? "open")
        title: "Password"; note: root.secret || "Saved"
        Btn { icon: root.secret ? "visibility_off" : "visibility"; word: root.secret ? "Hide" : "Show"; onClicked: { if (root.secret) Net.secrets = {}; else Net.go("password", { uuid: root.uuid }); } }
        Btn { visible: root.secret !== ""; icon: "content_copy"; word: "Copy"; onClicked: Quickshell.execDetached(["wl-copy", "--sensitive", "--", root.secret]) }
        Btn { icon: "edit"; word: "Change"; onClicked: root.again() }
    }
    SetRow {
        visible: root.wifi && !(root.p?.sec ?? "").startsWith("eap")
        title: "Let a phone join"; note: "A code for its camera, so nobody has to type the password"
        Btn { icon: root.code ? "expand_less" : "qr_code_2"; word: root.code ? "Hide" : "Show the code"; onClicked: { root.code = !root.code; if (root.code && !root.secret) Net.go("password", { uuid: root.uuid }); } }
    }
    Loader { width: root.width; active: root.code && (root.secret !== "" || ["open", "owe"].includes(root.p?.sec ?? "")); visible: active; sourceComponent: WifiCode { ssid: root.p?.ssid ?? ""; sec: root.p?.sec ?? "psk"; password: root.secret; hidden: root.p?.hidden ?? false } }
    Item {
        width: root.width; height: 54
        Row {
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 8
            Btn { visible: root.p?.on ?? false; icon: "link_off"; word: "Disconnect"; onClicked: Net.go("down", { uuid: root.uuid }) }
            Btn { danger: root.sure; icon: "delete"; word: root.sure ? "Forget it?" : "Forget"; onClicked: { if (root.sure) Net.go("forget", { uuid: root.uuid }); else { root.sure = true; calm.start(); } } }
        }
        Timer { id: calm; interval: 4000; onTriggered: root.sure = false }
    }
}
