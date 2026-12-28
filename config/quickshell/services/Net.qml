pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Networks for the settings and the popout, through scripts/net.py. It runs only while something uses it.
Singleton {
    id: root
    property int users: 0
    property var state: null
    property string error: ""
    property var result: null             // how the last attempt to connect ended
    property var secrets: ({})            // uuid: password, once asked for
    property bool swapping: false         // changing between wpa_supplicant and iwd
    signal ended(var r)
    signal note(bool ok, string text)
    signal vpn(var v)                     // a VPN was added, or what it lacks
    signal campus(var file)               // what an .eap-config file says
    readonly property var nets: state?.nets ?? []
    readonly property var saved: state?.saved ?? []
    readonly property var now: nets.find(n => n.on) ?? null
    readonly property string trying: state?.trying ?? ""
    function net(ssid) { return nets.find(n => n.ssid === ssid) ?? null; }
    function profile(uuid) { return saved.find(s => s.uuid === uuid) ?? null; }
    function bars(n) { return ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][Math.max(0, Math.min(4, Math.round(n / 25)))]; }
    function sec(s) { return ({ open: "Open", owe: "Open, encrypted", wep: "WEP, not safe", psk: "WPA2", sae: "WPA3", eap: "Enterprise", eap192: "Enterprise, WPA3" })[s] ?? ""; }
    function go(what, o = {}) { if (serve.running) serve.write(JSON.stringify(Object.assign({ do: what }, o)) + "\n"); }
    function connectTo(o) { result = null; go("connect", o); }

    Process {
        id: serve
        running: root.users > 0
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", Quickshell.shellPath("scripts/net.py"), "serve"]
        stdout: SplitParser {
            onRead: line => {
                let m; try { m = JSON.parse(line); } catch (e) { return; }
                if (m.state !== undefined) { root.state = m.state; root.error = m.error ?? ""; }
                if (m.result) { root.result = m.result; root.ended(m.result); }
                if (m.note) root.note(m.note.ok, m.note.text);
                if (m.vpn) root.vpn(m.vpn);
                if (m.campus) root.campus(m.campus);
                if (m.password) root.secrets = Object.assign({}, root.secrets, { [m.password.uuid]: m.password.text });
            }
        }
        onExited: { root.secrets = {}; root.result = null; if (root.users > 0) again.start(); }
    }
    onUsersChanged: serve.running = users > 0
    Timer { id: again; interval: 2500; onTriggered: serve.running = root.users > 0 }

    // wpa_supplicant or iwd below NetworkManager. Goes back by itself if NetworkManager does not find the card again
    function engine(to) { if (!swap.running) { swap.to = to; swapping = true; swap.running = true; } }
    Process {
        id: swap
        property string to
        command: ["pkexec", "bash", "-c", `
            set -e
            f=/etc/NetworkManager/conf.d/90-ararya-wifi.conf
            card() { for i in $(seq 25); do nmcli -t -f TYPE,STATE device 2>/dev/null | grep '^wifi:' | grep -qv unavailable && return 0; sleep 1; done; return 1; }
            wpa() { rm -f "$f"; systemctl disable --now iwd >/dev/null 2>&1 || true; systemctl restart NetworkManager; }
            if [ "$1" = iwd ]; then
                [ -x /usr/lib/iwd/iwd ] || pacman -S --needed --noconfirm iwd >/dev/null || { echo "iwd could not be installed. Update the system first, then try again" >&2; exit 1; }
                printf '%s\\n' '# Written by Ararya Shell Settings' '[device]' 'wifi.backend=iwd' > "$f"
                systemctl stop wpa_supplicant 2>/dev/null || true
                systemctl enable --now iwd >/dev/null 2>&1 && systemctl restart NetworkManager && card || { wpa; echo "iwd did not find the Wi-Fi card, so wpa_supplicant is back" >&2; exit 1; }
            else wpa; fi`, "ararya-wifi", to]
        stderr: StdioCollector { id: why }
        onExited: code => { root.swapping = false; root.note(code === 0, code === 0 ? "Wi-Fi now runs on " + (to === "iwd" ? "iwd" : "wpa_supplicant") : code === 126 || code === 127 ? "Nothing was changed" : why.text.trim().split("\n").pop() || "That did not work"); }
    }
}
