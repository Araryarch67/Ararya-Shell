import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.dialogs

// Campus and company networks. An account and a password are enough for most; everything else is under "More options".
Column {
    id: root
    property string ssid
    property string sec: "eap"
    property string uuid: ""              // a saved one gets the new values
    property bool hidden: false
    property var file: null               // from an .eap-config file
    property bool more: false
    property bool cert: false             // sign in with a certificate
    property string method: "auto"
    property string inner: "mschapv2"
    property string ca: "system"          // system, none, or a file
    property bool tls10: false
    property string bad: ""
    signal send(var o)
    signal cancel()
    width: parent?.width ?? 0
    spacing: 10
    readonly property var profile: Net.profile(uuid)
    readonly property string realm: /@(.+)$/.exec(who.text.trim())?.[1] ?? ""
    readonly property string domain: names.text.trim()
    Component.onCompleted: {
        const e = profile?.eap;
        if (e) { method = e.method || "auto"; inner = e.inner || "mschapv2"; who.value = e.identity; outer.value = e.anonymous; names.value = e.domain; names.mine = e.domain !== ""; ca = e.checked ? "system" : "none"; cert = method === "tls"; }
        if (file) { method = file.method; inner = file.inner; outer.value = file.anonymous; names.value = file.domain; names.mine = true; ca = file.ca; cert = method === "tls"; }
        who.take();
    }
    // most campuses run the sign-in on a server under their own name
    onRealmChanged: if (!names.mine) names.value = realm
    function go() {
        bad = "";
        const id = who.text.trim();
        if (!id) { bad = "Write your account"; return who.take(); }
        if (ssid === "eduroam" && !realm) { bad = "eduroam needs the whole account, like name@campus.ac.id"; return who.take(); }
        if (!cert && !pass.text) { bad = "Write your password"; return pass.take(); }
        if (cert && !certFile.path) { bad = "Choose the certificate you were given"; return; }
        send({ ssid, sec, uuid, hidden, eap: { method: cert ? "tls" : method, inner, identity: id, password: pass.text, anonymous: outer.text.trim(), ca, domain, cert: certFile.path, key: keyFile.path, keyPassword: pass.text, tls10 } });
    }
    component Line: Row {
        property string word
        default property alias kids: slot.data
        width: root.width; spacing: 12
        Label { width: 130; anchors.verticalCenter: parent.verticalCenter; text: parent.word; color: Theme.variant; elide: Text.ElideRight }
        Item { id: slot; width: parent.width - 142; height: childrenRect.height }
    }
    component Pick: Rectangle {
        id: pick
        property string path
        property string hint
        width: parent.width; height: 34; radius: 17; color: Theme.surface
        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: pick.path ? "description" : "attach_file"; size: 17; color: Theme.variant }
        Label { x: 38; width: parent.width - 54; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: pick.path ? pick.path.split("/").pop() : pick.hint; color: pick.path ? Theme.text : Theme.dim }
        StateLayer { onClicked: ask.open() }
        FileDialog { id: ask; title: pick.hint; onAccepted: pick.path = decodeURIComponent(String(selectedFile)).replace("file://", "") }
    }

    Row {
        visible: !root.file
        spacing: 8
        Chips { options: [{ name: "Account and password", value: false }, { name: "Certificate", value: true }]; value: root.cert; onPicked: v => root.cert = v }
    }
    Line { word: "Account"; Field { id: who; width: parent.width; hint: root.file?.suffix ? "name@" + root.file.suffix : root.ssid === "eduroam" ? "name@campus.ac.id" : "Student or staff account"; onSent: pass.take() } }
    Line { visible: root.cert; word: "Certificate"; Pick { id: certFile; hint: "Choose a .p12, .pfx or .pem file" } }
    Line { visible: root.cert && /\.(pem|crt|cer)$/i.test(certFile.path); word: "Private key"; Pick { id: keyFile; hint: "Choose the key file" } }
    Line {
        word: root.cert ? "Its password" : "Password"
        Field { id: pass; width: parent.width; echoMode: eye.on ? TextInput.Normal : TextInput.Password; onSent: root.go() }
        IconButton { id: eye; property bool on: false; anchors { right: pass.right; rightMargin: 2 } y: 1; icon: on ? "visibility_off" : "visibility"; tone: Theme.variant; onClicked: on = !on }
    }

    Rectangle {
        width: root.width; height: 36; radius: 18; color: "transparent"
        Row { anchors.verticalCenter: parent.verticalCenter; spacing: 6; Icon { text: root.more ? "expand_less" : "expand_more"; size: 18; color: Theme.accent } Label { height: 20; verticalAlignment: Text.AlignVCenter; text: root.more ? "Fewer options" : "More options"; color: Theme.accent; bold: true } }
        StateLayer { onClicked: root.more = !root.more }
    }
    Column {
        visible: root.more
        width: root.width; spacing: 12
        Line {
            visible: !root.cert; word: "Method"
            Chips { width: parent.width; value: root.method; options: [{ name: "Automatic", value: "auto" }, { name: "PEAP", value: "peap" }, { name: "TTLS", value: "ttls" }, { name: "PWD", value: "pwd" }, { name: "FAST", value: "fast" }]; onPicked: v => { root.method = v; if (v === "peap" || v === "fast") root.inner = root.inner === "gtc" ? "gtc" : "mschapv2"; } }
        }
        Line {
            visible: !root.cert && ["peap", "ttls", "fast"].includes(root.method); word: "Inner sign-in"
            Chips {
                width: parent.width; value: root.inner
                options: root.method === "ttls" ? [{ name: "MSCHAPv2", value: "mschapv2-plain" }, { name: "PAP", value: "pap" }, { name: "EAP-MSCHAPv2", value: "mschapv2" }, { name: "MSCHAP", value: "mschap" }, { name: "CHAP", value: "chap" }, { name: "GTC", value: "gtc" }, { name: "MD5", value: "md5" }]
                    : [{ name: "MSCHAPv2", value: "mschapv2" }, { name: "GTC", value: "gtc" }].concat(root.method === "peap" ? [{ name: "MD5", value: "md5" }] : [])
                onPicked: v => root.inner = v
            }
        }
        Line { visible: !root.cert && root.method !== "pwd"; word: "Outer name"; Field { id: outer; width: parent.width; hint: "Optional, like anonymous@" + (root.realm || "campus.ac.id") } }
        Line {
            visible: root.method !== "pwd" || root.cert; word: "Server check"
            Chips { width: parent.width; value: ["system", "none"].includes(root.ca) ? root.ca : "file"; options: [{ name: "Known authorities", value: "system" }, { name: "Certificate file", value: "file" }, { name: "Off", value: "none" }]; onPicked: v => { if (v === "file") caAsk.open(); else root.ca = v; } }
            FileDialog { id: caAsk; title: "The campus certificate"; onAccepted: root.ca = decodeURIComponent(String(selectedFile)).replace("file://", "") }
        }
        Label { visible: !["system", "none"].includes(root.ca); x: 142; width: root.width - 142; elide: Text.ElideMiddle; color: Theme.dim; font.pixelSize: Theme.px(12); text: root.file ? "From the campus file" : root.ca }
        Line { visible: root.ca !== "none" && (root.method !== "pwd" || root.cert); word: "Server name"; Field { id: names; property bool mine: false; width: parent.width; hint: "campus.ac.id"; input.onTextEdited: mine = true } }
        SetRow { title: "Old TLS versions"; note: "Only for networks with an old server"; Toggle { on: root.tls10; onToggled: root.tls10 = !root.tls10 } }
    }
    Rectangle {
        visible: text !== ""
        readonly property string text: root.ca === "none" ? "Without the check, someone who copies this network's name can collect your password." + (root.inner === "pap" && root.method === "ttls" ? " PAP even hands it over readable." : "") + " Use it only if the campus gives no certificate."
            : !root.domain && root.ca === "system" && root.method !== "pwd" && who.text !== "" && pass.text !== "" ? "Fill in the server name under More options, so only the real network gets your password." : ""
        width: root.width; height: warn.implicitHeight + 20; radius: 16; color: Qt.alpha(Theme.critical, 0.14)
        Icon { id: sign; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "gpp_maybe"; size: 20; color: Theme.critical }
        Label { id: warn; x: 46; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.Wrap; font.pixelSize: Theme.px(12); text: parent.text }
    }
    Label { visible: root.bad !== ""; width: root.width; wrapMode: Text.Wrap; text: root.bad; color: Theme.critical }
    Row {
        anchors.right: parent.right; spacing: 8
        Btn { word: "Cancel"; onClicked: root.cancel() }
        Btn { main: true; word: "Connect"; onClicked: root.go() }
    }
}
