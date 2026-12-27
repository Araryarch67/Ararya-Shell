import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.dialogs

Column {
    id: root
    spacing: 18
    readonly property var st: Net.state
    readonly property bool wifi: !!st?.wifi
    readonly property bool on: wifi && st.on
    property var campus: null
    property string adding: ""            // hidden, campus
    property string said: ""
    property bool fine: true
    readonly property var seen: Net.nets.map(n => n.ssid)
    readonly property var away: Net.saved.filter(s => s.type === "wifi" && !s.hotspot && !seen.includes(s.ssid)).map(s => s.ssid).filter((s, i, a) => a.indexOf(s) === i)
    readonly property var spot: Net.saved.find(s => s.hotspot) ?? null
    Component.onCompleted: Net.users++
    Component.onDestruction: Net.users--
    Connections {
        target: Net
        function onNote(ok, text) { root.fine = ok; root.said = text; hush.restart(); }
        function onCampus(f) { root.campus = f; root.adding = "campus"; }
        function onEnded(r) { if (r.ok) root.adding = ""; else if (root.adding || !root.seen.includes(r.ssid)) { root.fine = false; root.said = r.text; hush.restart(); } }
    }
    Timer { id: hush; interval: 7000; onTriggered: root.said = "" }
    FileDialog { id: campusAsk; title: "The file from your campus"; nameFilters: ["Campus files (*.eap-config *.xml)", "All files (*)"]; onAccepted: Net.go("import", { path: decodeURIComponent(String(selectedFile)).replace("file://", "") }) }
    FileDialog { id: vpnAsk; title: "A VPN file"; nameFilters: ["VPN files (*.conf *.ovpn)", "All files (*)"]; onAccepted: Net.go("import", { path: decodeURIComponent(String(selectedFile)).replace("file://", "") }) }

    // what is going on now
    Rectangle {
        width: root.width; height: 96; radius: 28; color: Theme.selected
        readonly property var cable: root.st?.wired.find(w => w.on) ?? null
        Rectangle { id: bubble; x: 20; anchors.verticalCenter: parent.verticalCenter; width: 56; height: 56; radius: 20; color: Theme.accent; Icon { anchors.centerIn: parent; size: 28; filled: true; color: Theme.accentText; text: Net.now ? Net.bars(Net.now.strength) : parent.parent.cable ? "lan" : "wifi_off" } }
        Column {
            anchors { left: bubble.right; leftMargin: 18; right: web.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 3
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(18); color: Theme.selectedText; text: Net.now ? Net.now.ssid : parent.parent.cable ? "Ethernet" : root.st ? "Not connected" : Net.error ? "NetworkManager does not answer" : "Looking..." }
            Label { width: parent.width; elide: Text.ElideRight; color: Theme.selectedText; opacity: 0.8; text: { const d = Net.now ? root.st.wifi : parent.parent.cable; return root.st?.portal ? "This network wants you to sign in on a web page" : d ? [d.address[0]?.split("/")[0], d.speed + " Mb/s", Net.now && parent.parent.cable ? "Ethernet too" : ""].filter(x => x).join(", ") : Net.trying ? "Connecting to " + Net.trying : ""; } }
        }
        Btn { id: web; visible: root.st?.portal ?? false; width: visible ? implicitWidth : 0; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } main: true; icon: "open_in_browser"; word: "Sign in"; onClicked: Quickshell.execDetached(["xdg-open", root.st.check || "http://detectportal.firefox.com/canonical.html"]) }
    }
    Rectangle {
        visible: root.said !== ""
        width: root.width; height: tell.implicitHeight + 24; radius: 18; color: root.fine ? Theme.card : Qt.alpha(Theme.critical, 0.16)
        Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: root.fine ? "check_circle" : "error"; size: 20; color: root.fine ? Theme.accent : Theme.critical }
        Label { id: tell; x: 48; width: parent.width - 64; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.Wrap; text: root.said }
    }

    Group {
        visible: root.wifi
        title: "Wi-Fi"
        SetRow { title: "Wi-Fi"; note: root.st?.hard === false ? "Turned off with a key or a switch on the computer" : ""; Toggle { enabled: root.st?.hard ?? true; on: root.on; onToggled: Net.go("wifi", { on: !root.on }) } }
        Label { visible: root.on && Net.nets.length === 0; leftPadding: 20; height: 44; verticalAlignment: Text.AlignVCenter; text: "Searching for networks..."; color: Theme.dim }
        Repeater { model: ScriptModel { values: root.on ? root.seen : [] } NetItem { required property string modelData; ssid: modelData } }
    }
    Group {
        visible: root.on
        title: "Add a network"
        SetRow {
            title: "Campus or company"; note: "eduroam and others with an account. A file from the campus fills in everything"
            Btn { icon: "description"; word: "Campus file"; onClicked: campusAsk.open() }
            Btn { icon: "school"; word: "Set up"; onClicked: { root.campus = null; root.adding = root.adding === "campus" ? "" : "campus"; } }
        }
        Loader {
            x: 18; width: root.width - 36
            active: root.adding === "campus"; visible: active
            sourceComponent: Column {
                spacing: 10; bottomPadding: 12
                Label { visible: !!root.campus; width: parent.width; wrapMode: Text.Wrap; color: Theme.accent; bold: true; text: root.campus?.campus || "Ready to sign in" }
                Field { id: which; width: parent.width; value: root.campus?.ssids[0] ?? "eduroam"; hint: "Name of the network" }
                EapForm { ssid: which.text.trim(); file: root.campus; uuid: Net.saved.find(s => s.type === "wifi" && s.ssid === ssid)?.uuid ?? ""; hidden: !root.seen.includes(ssid); onCancel: root.adding = ""; onSend: o => { root.said = ""; Net.connectTo(o); } }
            }
        }
        SetRow { title: "Hidden network"; note: "One that does not show its name"; Btn { icon: "visibility_off"; word: "Add"; onClicked: root.adding = root.adding === "hidden" ? "" : "hidden" } }
        Loader {
            x: 18; width: root.width - 36
            active: root.adding === "hidden"; visible: active
            sourceComponent: Column {
                id: hid
                property string sec: "psk"
                spacing: 10; bottomPadding: 12
                Field { id: hname; width: parent.width; hint: "Name of the network"; Component.onCompleted: take() }
                Chips { width: parent.width; value: hid.sec; options: [{ name: "WPA2", value: "psk" }, { name: "WPA3", value: "sae" }, { name: "Enterprise", value: "eap" }, { name: "Open", value: "open" }, { name: "WEP", value: "wep" }]; onPicked: v => hid.sec = v }
                Field { id: hpass; visible: ["psk", "sae", "wep"].includes(hid.sec); width: parent.width; hint: "Password"; echoMode: TextInput.Password; onSent: add.clicked() }
                EapForm { visible: hid.sec === "eap"; ssid: hname.text.trim(); hidden: true; onCancel: root.adding = ""; onSend: o => Net.connectTo(o) }
                Row {
                    visible: hid.sec !== "eap"; anchors.right: parent.right; spacing: 8
                    Btn { word: "Cancel"; onClicked: root.adding = "" }
                    Btn { id: add; main: true; word: "Connect"; onClicked: if (hname.text.trim()) Net.connectTo({ ssid: hname.text.trim(), sec: hid.sec, password: hpass.text, hidden: true }) }
                }
            }
        }
    }
    Group { visible: root.away.length > 0; title: "Saved, not in range"; Repeater { model: ScriptModel { values: root.away } NetItem { required property string modelData; ssid: modelData } } }

    Group {
        visible: (root.st?.wired.length ?? 0) > 0
        title: "Ethernet"
        Repeater {
            model: ScriptModel { values: (root.st?.wired ?? []).map(w => w.dev) }
            Column {
                id: wire
                required property string modelData
                readonly property var w: root.st.wired.find(w => w.dev === modelData) ?? null
                property bool open: false
                width: root.width
                SetRow { title: wire.w?.on ? "Connected" : wire.w?.plugged ? "Not connected" : "No cable"; note: [wire.modelData, wire.w?.on ? wire.w.speed + " Mb/s" : ""].filter(x => x).join(", "); IconButton { visible: !!wire.w?.uuid; icon: wire.open ? "expand_less" : "settings"; tone: Theme.variant; onClicked: wire.open = !wire.open } }
                Loader { width: wire.width; active: wire.open && !!wire.w?.uuid; visible: active; sourceComponent: NetInfo { uuid: wire.w?.uuid ?? "" } }
            }
        }
    }
    Group {
        visible: root.wifi && root.st.wifi.ap
        title: "Share this connection"
        SetRow {
            title: "Hotspot"; note: !root.st?.dnsmasq ? "Needs the small package dnsmasq" : Net.now ? "Your Wi-Fi connection pauses while it runs, sharing works best over the cable" : "Other devices use the internet of this computer"
            Btn { visible: !root.st?.dnsmasq; icon: "download"; word: "Install"; onClicked: Jobs.install("The hotspot", ["dnsmasq"]) }
            Toggle { enabled: root.st?.dnsmasq ?? false; on: root.spot?.on ?? false; onToggled: { if (on) Net.go("hotspot", { on: false }); else if (!hot.visible) hot.visible = true; else hot.go(); } }
        }
        Column {
            id: hot
            visible: false; x: 18; width: root.width - 36; spacing: 10; bottomPadding: 12
            property bool fast: false
            function go() { Net.go("hotspot", { on: true, ssid: hotName.text.trim() || "Ararya", password: hotPass.text, fast }); }
            Field { id: hotName; width: parent.width; value: root.spot?.ssid || "Ararya"; hint: "Name" }
            Field { id: hotPass; width: parent.width; hint: "Password, at least 8 characters"; onSent: hot.go() }
            Row { spacing: 8; Chips { width: 330; value: hot.fast; options: [{ name: "2.4 GHz, reaches further", value: false }, { name: "5 GHz, faster", value: true }]; onPicked: v => hot.fast = v } }
            Btn { anchors.right: parent.right; main: true; word: "Start"; onClicked: hot.go() }
        }
        Loader { width: root.width; active: (root.spot?.on ?? false) && hotPass.text.length > 7; visible: active; sourceComponent: WifiCode { ssid: root.spot?.ssid ?? ""; password: hotPass.text } }
    }
    Group {
        title: "VPN"
        SetRow { title: "Add a VPN"; note: "A WireGuard or OpenVPN file from your provider or office"; Btn { icon: "add"; word: "Open file"; onClicked: vpnAsk.open() } }
        Repeater {
            model: ScriptModel { values: Net.saved.filter(s => s.type === "vpn").map(s => s.uuid) }
            SetRow {
                id: vpn
                required property string modelData
                readonly property var p: Net.profile(modelData)
                property bool sure: false
                title: p?.name ?? ""; note: p?.busy ? "Connecting..." : p?.on ? "Connected" : p?.vpn === "wireguard" ? "WireGuard" : "VPN"
                Btn { danger: vpn.sure; icon: "delete"; word: vpn.sure ? "Remove it?" : ""; onClicked: { if (vpn.sure) Net.go("forget", { uuid: vpn.modelData }); else vpn.sure = true; } }
                Toggle { anchors.verticalCenter: parent.verticalCenter; on: vpn.p?.on ?? false; onToggled: Net.go(on ? "down" : "up", { uuid: vpn.modelData }) }
            }
        }
    }
    Group {
        visible: root.wifi
        title: "Wi-Fi engine"
        SetRow {
            id: eng
            property string ask: ""
            title: ask ? "Change to " + ask + "?" : "Engine"
            note: Net.swapping ? "Changing, this takes up to half a minute..." : ask ? "The internet stops for a few seconds." + (ask === "iwd" && !root.st.iwd ? " iwd gets installed." : "") + " Saved networks stay." : "wpa_supplicant works everywhere. iwd is newer and connects faster. Campus networks work with both"
            Btn { visible: eng.ask !== "" && !Net.swapping; word: "Cancel"; onClicked: eng.ask = "" }
            Btn { visible: eng.ask !== "" && !Net.swapping; main: true; word: "Change"; onClicked: { Net.engine(eng.ask); eng.ask = ""; } }
            Chips { visible: eng.ask === "" && !Net.swapping; width: 210; value: root.st?.backend ?? ""; options: [{ name: "wpa_supplicant", value: "wpa_supplicant" }, { name: "iwd", value: "iwd" }]; onPicked: v => { if (v !== value) eng.ask = v; } }
        }
    }
}
