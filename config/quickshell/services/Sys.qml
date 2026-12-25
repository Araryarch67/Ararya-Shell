pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config

// Status sistem yang dipakai bar, OSD, dan dashboard
Singleton {
    id: root

    // ---- suara
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property int volume: Math.round((audio?.volume ?? 0) * 100)
    readonly property bool muted: !audio || audio.muted
    readonly property string volumeIcon: muted || volume === 0 ? "volume_off" : (volume < 34 ? "volume_mute" : (volume < 67 ? "volume_down" : "volume_up"))
    // names people know instead of those of the chips
    function device(n) {
        const text = n.description || n.nickname || n.name;
        if (!/^alsa_(output|input)\.pci/.test(n.name)) return text;
        const hdmi = /hdmi/i.test(n.name) ? /extra(\d)/.exec(n.name) : null;
        if (/hdmi/i.test(n.name)) return "Screen or TV (HDMI" + (hdmi ? " " + (Number(hdmi[1]) + 1) : "") + ")";
        if (/analog/.test(n.name)) return n.isSink ? "Speakers and headphone jack" : "Built-in microphone and jack";
        return text;
    }
    readonly property real loudest: Config.s.boost ? 1.5 : 1
    function changeVolume(step) { if (audio) audio.volume = Math.max(0, Math.min(loudest, audio.volume + step * 0.05)); }
    function toggleMute() { if (audio) audio.muted = !audio.muted; }
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // the graphics card for all apps, see scripts/gpu.py
    property string gpu: "auto"
    FileView { path: (Quickshell.env("ARARYA_HYPR") || Quickshell.env("HOME") + "/.config/hypr") + "/gpu-data.lua"; printErrors: false; watchChanges: true; onFileChanged: reload(); onLoaded: root.gpu = /^-- mode: (\w+)/m.exec(text())?.[1] ?? "auto"; onLoadFailed: root.gpu = "auto" }
    function onCard(command) { return gpu === "auto" ? command : [Quickshell.shellPath("scripts/bin/ararya-gpu"), gpu, ...command]; }

    // ---- kecerahan
    property int lightNow: 0
    property int lightMax: 0
    readonly property int light: lightMax > 0 ? Math.round(lightNow / lightMax * 100) : 0
    readonly property string lightIcon: light < 34 ? "brightness_low" : (light < 67 ? "brightness_medium" : "brightness_high")
    property string lamp: ""           // which backlight: Intel, AMD and NVIDIA all call it something else
    Process {
        id: lamps
        running: true
        command: ["bash", Quickshell.shellPath("scripts/light.sh"), "pick"]
        stdout: StdioCollector { onStreamFinished: { const f = text.trim().split(" "); if (f.length < 3) return; root.lightNow = Number(f[1]); root.lightMax = Number(f[2]); root.lamp = f[0]; } }
    }
    // a program that changes it is noticed at once; keys that the firmware handles, a little later
    FileView {
        id: lightFile
        path: root.lamp ? `/sys/class/backlight/${root.lamp}/brightness` : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.lightNow = parseInt(text()) || 0
    }
    function setLight(v) {
        const p = Math.round(Math.max(0.01, Math.min(1, v)) * 100);
        lightNow = Math.round(p / 100 * lightMax);
        Quickshell.execDetached(["brightnessctl", "-q", ...(lamp ? ["-d", lamp] : []), "set", p + "%"]);
    }
    function setVolume(v) { if (audio) audio.volume = Math.max(0, Math.min(loudest, v)); }
    Timer { interval: 3000; running: root.lamp !== ""; repeat: true; onTriggered: lightFile.reload() }

    // ---- jaringan
    property string net: ""
    property bool vpn: false
    readonly property string netIcon: net === "ethernet" ? "lan" : net === "wifi" ? "wifi" : net === "gsm" ? "signal_cellular_alt" : net === "bt" ? "bluetooth_connected" : "wifi_off"
    Process {
        id: nm
        running: true
        command: ["nmcli", "-t", "-f", "TYPE,STATE", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                const up = text.split("\n").map(l => l.split(":")).filter(f => (f[1] ?? "").startsWith("connected")).map(f => f[0]);
                root.net = up.find(t => t === "ethernet") ?? up.find(t => t === "wifi") ?? up.find(t => t === "gsm" || t === "bt") ?? "";
                root.vpn = up.some(t => ["vpn", "wireguard", "tun"].includes(t));
            }
        }
    }
    Timer { id: nmWait; interval: 400; onTriggered: nm.running = true }
    Process {
        id: nmListen
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "nmcli", "monitor"]
        stdout: SplitParser { onRead: nmWait.restart() }
        onExited: nmAgain.start()       // NetworkManager was not there yet, or was restarted
    }
    Timer { id: nmAgain; interval: 8000; onTriggered: { nmListen.running = true; nm.running = true; } }

    // ---- clock: 14:05, or 2:05 PM
    function hours(d) { return Config.s.clock12 ? String(d.getHours() % 12 || 12) : Qt.formatTime(d, "HH"); }
    function time(d) { return Config.s.clock12 ? Qt.formatTime(d, "h:mm AP") : Qt.formatTime(d, "HH:mm"); }

    // ---- bluetooth
    readonly property bool btOn: Bluetooth.defaultAdapter?.enabled ?? false
    readonly property bool btUsed: Bluetooth.devices.values.some(d => d.connected)
    readonly property string btIcon: !btOn ? "bluetooth_disabled" : (btUsed ? "bluetooth_connected" : "bluetooth")

    // ---- baterai dan mode daya
    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: dev?.isLaptopBattery ?? false
    readonly property int battery: Math.round((dev?.percentage ?? 0) * 100)
    readonly property bool plugged: !UPower.onBattery
    readonly property bool low: hasBattery && !plugged && battery <= 20
    readonly property string profile: PowerProfiles.profile === PowerProfile.PowerSaver ? "power saver"
        : (PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced")
    function nextProfile() {
        const p = PowerProfiles.profile;
        if (p === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced;
        else if (p === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile) PowerProfiles.profile = PowerProfile.Performance;
        else PowerProfiles.profile = PowerProfile.PowerSaver;
    }

    // ---- CPU dan RAM, hanya dibaca selama dashboard terbuka
    property real cpu: 0
    property real ram: 0
    property var last: null
    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const n = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
            const now = { idle: n[3] + n[4], total: n.reduce((a, b) => a + b, 0) };
            if (root.last && now.total > root.last.total)
                root.cpu = 1 - (now.idle - root.last.idle) / (now.total - root.last.total);
            root.last = now;
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"
        onLoaded: {
            const v = k => Number(new RegExp(k + ":\\s+(\\d+)").exec(text())?.[1] ?? 0);
            root.ram = 1 - v("MemAvailable") / Math.max(1, v("MemTotal"));
            root.ramText = `${((v("MemTotal") - v("MemAvailable")) / 1048576).toFixed(1)} / ${(v("MemTotal") / 1048576).toFixed(1)} GB`;
        }
    }
    property real disk: 0
    property string diskText: ""
    property string ramText: ""
    property int temp: 0
    property string cpuName: ""
    property string uptime: ""
    Process {
        id: slow
        command: ["sh", "-c", "df -B1 --output=used,size / | tail -1; { for z in /sys/class/thermal/thermal_zone*; do [ \"$(cat $z/type 2>/dev/null)\" = x86_pkg_temp ] && cat $z/temp; done; for h in /sys/class/hwmon/*; do case $(cat $h/name 2>/dev/null) in k10temp|zenpower|coretemp|cpu_thermal) cat $h/temp1_input;; esac; done; } 2>/dev/null | head -1; echo; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2; cut -d' ' -f1 /proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").map(x => x.trim()).filter(x => x !== "");
                const [used, size] = l[0].split(/\s+/).map(Number);
                root.disk = used / Math.max(1, size);
                root.diskText = `${Math.round(used / 1e9)} / ${Math.round(size / 1e9)} GB`;
                if (/^\d+$/.test(l[1])) root.temp = Math.round(Number(l[1]) / 1000);
                root.cpuName = (l.find(x => /[A-Za-z]/.test(x)) ?? "").replace(/\(R\)|\(TM\)|CPU|@.*$/g, "").replace(/\s+/g, " ").trim();
                const up = Number(l[l.length - 1]);
                const h = Math.floor(up / 3600), m = Math.floor(up % 3600 / 60);
                root.uptime = h > 0 ? `${h} h ${m} min` : `${m} min`;
            }
        }
    }
    Timer {
        interval: 5000; running: Shell.open === "dashboard"; repeat: true; triggeredOnStart: true
        onTriggered: slow.running = true
    }
    Timer {
        interval: 1000
        running: Shell.open === "dashboard"
        repeat: true
        triggeredOnStart: true
        onTriggered: { stat.reload(); mem.reload(); }
    }
}
