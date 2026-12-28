import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

Column {
    id: root
    spacing: 18
    property var facts: ({})
    property var zones: []
    property bool picking: false
    property string bad: ""
    Process {
        id: ask
        running: true
        command: ["sh", "-c", `echo "zone $(timedatectl show -P Timezone)"; echo "ntp $(timedatectl show -P NTP)"; echo "synced $(timedatectl show -P NTPSynchronized)"; echo "host $(hostnamectl hostname)"; . /etc/os-release; echo "os $PRETTY_NAME"; echo "kernel $(uname -r)"; echo "cpu $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/(R)\\|(TM)\\|CPU\\|@.*//g;s/  */ /g')"; echo "model $(cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name 2>/dev/null | tr '\\n' ' ')"; echo "ram $(awk '/MemTotal/{printf "%.0f GB", $2/1000000}' /proc/meminfo)"; echo "gpu $(lspci -mm | awk -F'"' '/"(VGA|3D|Display)/{n=$6; if (match(n,/\\[[^]]*\\]$/)) n=substr(n,RSTART+1,RLENGTH-2); print n}' | paste -sd, | sed 's/,/, /g')"; echo "hypr $(hyprctl version -j | grep -m1 '"tag"' | cut -d'"' -f4)"; echo "lang $LANG"; echo "installed $(stat -c %W / | xargs -I{} date -d @{} +'%-d %B %Y')"`]
        stdout: StdioCollector { onStreamFinished: { const o = {}; for (const l of text.trim().split("\n")) { const i = l.indexOf(" "); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim(); } root.facts = o; } }
    }
    Process { id: zone; running: root.picking && root.zones.length === 0; command: ["timedatectl", "list-timezones"]; stdout: StdioCollector { onStreamFinished: root.zones = text.trim().split("\n") } }
    Process { id: put; stderr: StdioCollector { id: why } onExited: code => { root.bad = code ? why.text.trim().split("\n").pop() : ""; ask.running = true; } }
    function set(...a) { bad = ""; put.command = a; put.running = true; }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Timer { running: true; interval: 60000; repeat: true; onTriggered: ask.running = true }

    Group {
        title: "Date and time"
        SetRow { title: Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy"); note: root.facts.ntp === "yes" ? root.facts.synced === "yes" ? "Exact, from the internet" : "Waiting for the internet" : "Kept by this computer alone"; Label { anchors.verticalCenter: parent.verticalCenter; text: Sys.time(clock.date); bold: true; font.pixelSize: Theme.px(24) } }
        SetRow { title: "Set by itself"; note: "Uses time servers on the internet"; Toggle { on: root.facts.ntp === "yes"; onToggled: root.set("timedatectl", "set-ntp", on ? "false" : "true") } }
        SetRow { title: "Time zone"; note: (root.facts.zone ?? "").replace(/_/g, " "); Btn { icon: root.picking ? "close" : "public"; word: root.picking ? "Close" : "Change"; onClicked: root.picking = !root.picking } }
        Column {
            visible: root.picking; x: 18; width: root.width - 36; spacing: 8; bottomPadding: 12
            Field { id: find; width: parent.width; hint: "Search a city, like Jakarta"; onVisibleChanged: if (visible) take() }
            ListView {
                width: parent.width; height: 220; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: root.zones.filter(z => z.toLowerCase().replace(/_/g, " ").includes(find.text.trim().toLowerCase()))
                delegate: Row2 { required property string modelData; width: ListView.view?.width ?? 0; implicitHeight: 38; icon: "location_on"; title: modelData.replace(/_/g, " ").replace(/\//g, ", "); selected: root.facts.zone === modelData; end: selected ? "check" : ""; onClicked: { root.set("timedatectl", "set-timezone", modelData); root.picking = false; } }
            }
        }
    }
    Label { visible: root.bad !== ""; leftPadding: 18; width: root.width - 18; wrapMode: Text.Wrap; color: Theme.critical; text: root.bad }
    Group {
        title: "This computer"
        SetRow { title: "Name"; note: "How others see it on the network and over Bluetooth"; Field { width: 240; value: root.facts.host ?? ""; wrong: !/^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(text) && text !== ""; onAccepted: t => { if (!wrong && t) root.set("hostnamectl", "set-hostname", t); } } }
        Repeater {
            model: [["Computer", "model"], ["Processor", "cpu"], ["Graphics", "gpu"], ["Memory", "ram"], ["System", "os"], ["Kernel", "kernel"], ["Hyprland", "hypr"], ["Installed on", "installed"]]
            Item {
                id: fact
                required property var modelData
                width: root.width; height: visible ? 34 : 0; visible: !!root.facts[modelData[1]]
                Label { x: 18; anchors.verticalCenter: parent.verticalCenter; text: fact.modelData[0]; color: Theme.dim }
                Label { x: 170; width: parent.width - 188; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: root.facts[fact.modelData[1]] ?? "" }
            }
        }
    }
    Group {
        title: "Mouse"
        SetRow {
            title: "Paste with a click of the wheel"; note: "Puts in the text you selected last. Off, the click still opens links in new tabs and closes tabs"
            Toggle { on: wheel.paste; onToggled: { wheel.paste = !wheel.paste; wheel.tell(wheel.paste ? "on" : "off"); } }
        }
        Process {
            id: wheel
            property bool paste: false
            function tell(what) { command = ["python3", "-I", Quickshell.shellPath("scripts/wheel.py"), what]; running = true; }
            Component.onCompleted: wheel.tell("state")
            stdout: StdioCollector { onStreamFinished: try { wheel.paste = JSON.parse(text).paste; } catch (e) {} }
        }
    }
    Group {
        title: "USB drives, memory cards and discs"
        SetChoice { title: "When you plug one in"; note: "The bar shows it as long as it is there, with a button to eject it"; key: "usb"; options: [{ name: "Ask", value: "ask" }, { name: "Open it", value: "open" }, { name: "Stay quiet", value: "quiet" }] }
    }
    Group {
        title: "More"
        Repeater {
            model: [
                { title: "Keyboard, mouse and touchpad", note: "Layout, speed, gestures", icon: "keyboard", run: () => { Shell.hyprSection = "input"; Shell.settingsPage = "hyprland"; } },
                { title: "Disks", note: "Space, formatting, partitions", icon: "hard_drive", run: () => Shell.disks = true },
                { title: "Updates and restore", note: "New versions, and the way back", icon: "system_update_alt", run: () => { Shell.updatesPage = 0; Shell.updates = true; } },
                { title: "Backup", note: "Your files on another disk", icon: "backup", run: () => Shell.backup = true },
                { title: "Monitor", note: "What uses the processor and the memory", icon: "monitoring", run: () => Shell.monitoring = true }
            ]
            SetRow { required property var modelData; title: modelData.title; note: modelData.note; Btn { icon: modelData.icon; word: "Open"; onClicked: modelData.run() } }
        }
    }
}
