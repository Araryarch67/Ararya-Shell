import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.disks
import qs.modules.settings
import qs.modules.dialogs

// Ararya Emulator: Windows, Android or another Linux in a window, with a real graphics card if there is one to spare
AppWindow {
    id: win
    title: "Ararya Emulator"
    onQuit: Shell.emulator = false
    readonly property var d: Emu.data
    readonly property var gpu: d.card
    property var plan: ({ kind: "windows11", iso: "", name: "Windows 11", ram: 8, cpus: 8, disk: 80, gpu: false, api: "36", tablet: false })
    readonly property var cards: [{ name: "Automatic", value: "auto" }, { name: "Built-in", value: "main" }, { name: "NVIDIA", value: "nvidia" }]
    property bool agreed: false          // to the terms of Google
    function set(o) { plan = Object.assign({}, plan, o); }
    readonly property var kinds: [
        { id: "windows11", name: "Windows 11", icon: "window", ram: 8, disk: 80, link: "https://www.microsoft.com/software-download/windows11" },
        { id: "windows10", name: "Windows 10", icon: "grid_view", ram: 6, disk: 64, link: "https://www.microsoft.com/software-download/windows10ISO" },
        { id: "linux", name: "Linux", icon: "terminal", ram: 4, disk: 40, link: "https://archlinux.org/download/" },
        { id: "android", name: "Android", icon: "android", ram: 4, disk: 32, link: "" },
        { id: "other", name: "Other", icon: "deployed_code", ram: 4, disk: 40, link: "https://www.freebsd.org/where/" }]
    readonly property int most: Math.max(2, Math.floor(d.ram / 1073741824) - 3)
    function human(b) { return b >= 1e9 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB"; }
    pages: [{ name: "Machines", icon: "stadia_controller", badge: Emu.running.length, body: machines }, { name: "New machine", icon: "add_circle", body: fresh }, { name: "Controls", icon: "sports_esports", title: "Keys, mouse and gamepad", body: hands }, { name: "Graphics card", icon: "view_in_ar", body: card }, { name: "virt-manager", icon: "dns", body: virt }]
    mood: Emu.error ? "worry" : Emu.busy ? "work" : Emu.running.length ? "happy" : "idle"
    says: Emu.error ? "That did not work. The reason is up there." : Emu.what === "start" ? "Insert coin. It is starting up" : Emu.loading ? "A phone is on its way. This takes a while" : page === 1 && plan.kind === "android" ? "No disc needed. I fetch Android from Google, with the Play Store in it." : page === 1 ? "Bring me a disc, an ISO file, and I build a machine around it."
        : page === 3 ? (Emu.virt.ready ? "The big control room is open. Mind the buttons." : "Want every knob there is? I can set up the control room.")
        : page === 2 ? (gpu.state === "ready" ? "The big card is off duty and waiting for a machine." : gpu.planned ? "Restart once, then the card is yours to give." : "Want a machine that plays real games? Lend it the big card.")
        : Emu.running.length ? "Player two has entered the arcade." : d.machines.length ? "Pick a machine and press start." : "This corner is empty. Shall we set up a machine?"
    Component.onCompleted: { Emu.refresh(); Emu.versions(); }
    Timer { running: true; repeat: true; interval: 2500; onTriggered: if (!Emu.busy) Emu.refresh() }
    Connections { target: Emu; function onDone(what, name) { if (what === "create") { win.page = 0; Emu.run("start", name); } } }

    component Note: Rectangle {
        id: ban
        property string icon: "error"
        property string words
        property color tone: Theme.critical
        default property alias extra: side.data
        width: parent?.width ?? 0; height: visible ? Math.max(54, say.implicitHeight + 26) : 0; radius: 20
        color: Qt.alpha(tone, 0.13)
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: ban.icon; size: 21; color: ban.tone }
        Label { id: say; anchors { left: parent.left; leftMargin: 52; right: side.left; rightMargin: 14; verticalCenter: parent.verticalCenter } wrapMode: Text.WordWrap; text: ban.words }
        Row { id: side; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8 }
    }
    component Dial: Item {
        id: dial
        property string title
        property int value
        property int from: 1
        property int to: 10
        property int step: 1
        property string unit
        signal moved(int v)
        width: parent?.width ?? 0; height: 46
        function put(v) { moved(Math.max(from, Math.min(to, Math.round(v / step) * step))); }
        Label { x: 18; anchors.verticalCenter: parent.verticalCenter; text: dial.title; font.pixelSize: Theme.px(14) }
        Slider {
            anchors { verticalCenter: parent.verticalCenter; right: num.left; rightMargin: 14 } width: parent.width - 260
            value: (dial.value - dial.from) / Math.max(1, dial.to - dial.from)
            onMoved: v => dial.put(dial.from + v * (dial.to - dial.from)); onScrolled: s => dial.put(dial.value + s * dial.step)
        }
        Label { id: num; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } width: 74; horizontalAlignment: Text.AlignRight; text: dial.value + " " + dial.unit; bold: true }
    }

    function local(u) { return decodeURIComponent(String(u)).replace("file://", ""); }
    FileDialog { id: isoAsk; property string to; title: "A disc image"; nameFilters: ["Disc images (*.iso *.img)", "All files (*)"]; onAccepted: { const p = win.local(selectedFile); if (to) Emu.run("insert", to, p); else win.set({ iso: p }); } }
    FileDialog { id: apkAsk; property string to; title: "An app for Android"; nameFilters: ["Android apps (*.apk)"]; onAccepted: Emu.run("apk", to, win.local(selectedFile)) }
    FolderDialog { id: folderAsk; property string to; title: "A folder to share"; onAccepted: Emu.run("set", to, { share: win.local(selectedFolder) }) }

    Component {
        id: machines
        Item {
            id: hall
            property string open: ""
            Column {
                id: notes
                width: parent.width; spacing: 10
                Note { visible: Emu.error !== ""; words: Emu.error; IconButton { icon: "close"; onClicked: Emu.error = "" } }
                Note { visible: win.d.missing.length > 0; words: "Missing: " + win.d.missing.join(", ") + ""
                    Btn { main: true; icon: "download"; word: "Install"; onClicked: Emu.setup("machines") } }
                Note { visible: !win.d.kvm; words: "Virtualization is off. Turn on VT-x or SVM in the BIOS" }
            }
            ListView {
                id: list
                anchors { top: notes.bottom; topMargin: notes.height > 0 ? 12 : 0; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 10; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: win.d.machines; objectProp: "name" }
                displaced: Transition { Anim { property: "y" } }
                delegate: Rectangle {
                    id: vm
                    required property var modelData
                    required property int index
                    readonly property var m: modelData
                    readonly property bool more: hall.open === m.name && !m.on
                    readonly property bool acting: Emu.busy && Emu.doing === m.name
                    readonly property bool droid: m.kind === "android"
                    readonly property var k: win.kinds.find(k => k.id === m.kind)
                    width: list.width; height: more ? 92 + opts.implicitHeight + 16 : 92; radius: 26; clip: true
                    color: Theme.card
                    border { width: m.on ? 1.5 : 0; color: Theme.accent }
                    Behavior on height { Anim {} }
                    Enter { of: vm; order: vm.index; dy: 36 }
                    Rectangle {
                        x: 18; y: 18; width: 56; height: 56; radius: vm.m.on ? 28 : 18; color: vm.m.on ? Theme.accent : Theme.selected
                        Behavior on radius { Anim {} } Behavior on color { CAnim {} }
                        Icon { anchors.centerIn: parent; text: vm.k?.icon ?? "terminal"; size: 26; color: vm.m.on ? Theme.accentText : Theme.selectedText }
                    }
                    Column {
                        x: 92; y: 24; width: parent.width - 92 - acts.width - 30; spacing: 3
                        Label { width: parent.width; elide: Text.ElideRight; text: vm.m.name; bold: true; font.pixelSize: Theme.px(17) }
                        Label { width: parent.width; elide: Text.ElideRight; color: vm.m.on ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(12)
                            text: vm.acting && Emu.what === "start" ? "Starting" : vm.acting && Emu.what === "apk" ? "Installing the app" : vm.m.paused ? "Paused" : vm.m.on && vm.droid ? (vm.m.booted ? `Running  \u00b7  adb -s ${vm.m.serial}` : "Android is starting up") : vm.m.on ? "Running" : [vm.droid ? vm.m.version : "", `${vm.m.ram} GB memory`, `${vm.m.cpus} threads`, `${win.human(vm.m.used)} of ${vm.m.disk} GB`, vm.m.gpu ? "Real graphics card" : ""].filter(x => x).join("  \u00b7  ") }
                    }
                    Row {
                        id: acts
                        anchors { right: parent.right; rightMargin: 18 } y: 25; spacing: 8
                        IconButton { visible: !vm.m.on; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: vm.more ? "expand_less" : "tune"; size: 20; onClicked: hall.open = vm.more ? "" : vm.m.name }
                        IconButton { visible: vm.droid && vm.m.booted === true && !vm.m.paused; implicitWidth: 42; implicitHeight: 42; color: Shell.pads === vm.m.name ? Theme.accent : Theme.selected; tone: Shell.pads === vm.m.name ? Theme.accentText : Theme.selectedText; icon: "sports_esports"; size: 20; onClicked: Shell.pads = Shell.pads === vm.m.name ? "" : vm.m.name }
                        IconButton { visible: vm.droid && vm.m.booted; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "install_mobile"; size: 20; onClicked: { apkAsk.to = vm.m.name; apkAsk.open(); } }
                        IconButton { visible: vm.droid && vm.m.booted; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "terminal"; size: 20; onClicked: Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'PATH="$PATH:$2"; exec adb -s "$1" shell', "sh", vm.m.serial, Emu.droid.sdk + "/platform-tools"])) }
                        IconButton { visible: vm.m.on && vm.m.iso !== ""; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "eject"; size: 20; onClicked: Emu.run("eject", vm.m.name) }
                        IconButton { visible: vm.m.on; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: vm.m.paused ? "play_arrow" : "pause"; size: 20; onClicked: Emu.run(vm.m.paused ? "resume" : "pause", vm.m.name) }
                        IconButton { visible: vm.m.on; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "restart_alt"; size: 20; onClicked: Emu.run("reset", vm.m.name) }
                        IconButton { visible: vm.m.on; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "power_settings_new"; size: 20; onClicked: Emu.run("stop", vm.m.name) }
                        HoldButton { visible: vm.m.on; implicitHeight: 42; icon: "power_off"; word: "Hold to cut power"; onHeld: { fill = 0; Emu.run("kill", vm.m.name); } }
                        Btn { visible: !vm.m.on; implicitHeight: 42; radius: 21; main: true; icon: vm.acting ? "hourglass_top" : "play_arrow"; word: vm.acting ? "Wait" : "Start"; onClicked: Emu.run("start", vm.m.name) }
                    }
                    Column {
                        id: opts
                        y: 92; width: parent.width; opacity: vm.more ? 1 : 0; visible: opacity > 0
                        Behavior on opacity { Anim { type: Anim.Effects } }
                        property var now: ({ ram: vm.m.ram, cpus: vm.m.cpus })
                        function put(o) { now = Object.assign({}, now, o); keep.restart(); }
                        Timer { id: keep; interval: 500; onTriggered: if (Emu.busy) restart(); else Emu.run("set", vm.m.name, opts.now) }
                        Dial { title: "Memory"; unit: "GB"; from: 2; to: win.most; value: opts.now.ram; onMoved: v => opts.put({ ram: v }) }
                        Dial { title: "Processor"; unit: "threads"; from: 2; to: win.d.cpus; step: 2; value: opts.now.cpus; onMoved: v => opts.put({ cpus: v }) }
                        SetRow { visible: vm.droid; title: "Tablet"; note: "A wide screen instead of a phone"; Toggle { on: opts.now.tablet ?? vm.m.tablet ?? false; onToggled: opts.put({ tablet: !on }) } }
                        SetRow { visible: vm.droid && (Emu.droid.cards ?? []).length > 0; title: "Drawn by"; note: "The graphics card that draws its games. The fast one uses more power"
                            Chips { width: 300; value: opts.now.card ?? vm.m.card ?? "auto"; options: win.cards; onPicked: v => opts.put({ card: v }) } }
                        SetRow { visible: !vm.droid; title: "Real graphics card"; note: win.gpu.state === "ready" ? win.gpu.name : "Set the card aside first, on the Graphics card page"; Toggle { enabled: win.gpu.state === "ready" || vm.m.gpu; on: opts.now.gpu ?? vm.m.gpu; onToggled: opts.put({ gpu: !on }) } }
                        SetRow { visible: !vm.droid; title: "Mouse for games"; note: "The window catches the mouse, for looking around in 3D. Ctrl + Alt + G lets it go"; Toggle { on: opts.now.games ?? vm.m.games; onToggled: opts.put({ games: !on }) } }
                        SetRow { visible: !vm.droid; title: "Start in full screen"; note: "Ctrl + Alt + F switches back"; Toggle { on: opts.now.full ?? vm.m.full; onToggled: opts.put({ full: !on }) } }
                        SetRow { visible: !vm.droid; title: "Disc"; note: vm.m.iso ? vm.m.iso.split("/").pop() : "Empty"
                            Row { spacing: 8
                                Btn { visible: vm.m.iso !== ""; icon: "eject"; word: "Take out"; onClicked: Emu.run("eject", vm.m.name) }
                                Btn { icon: "album"; word: "Choose"; onClicked: { isoAsk.to = vm.m.name; isoAsk.open(); } } } }
                        SetRow { visible: !vm.droid; title: "Internet"; note: "Without it the machine can not reach anything outside"; Toggle { on: opts.now.net ?? vm.m.net; onToggled: opts.put({ net: !on }) } }
                        SetRow { visible: vm.m.kind === "linux"; title: "Shared folder"; note: vm.m.share ? vm.m.share.split("/").pop() + ". Inside: sudo mount -t 9p shared /mnt" : "A folder of yours that the machine can read and write"
                            Row { spacing: 8
                                Btn { visible: vm.m.share !== ""; icon: "link_off"; word: "Stop"; onClicked: Emu.run("set", vm.m.name, { share: "" }) }
                                Btn { icon: "folder_open"; word: "Choose"; onClicked: { folderAsk.to = vm.m.name; folderAsk.open(); } } } }
                        SetRow { title: "Name"; note: newName.bad ? "Use letters, numbers and spaces, and a name that is free" : "Press Enter to change it"
                            Field { id: newName; readonly property bool bad: text !== vm.m.name && (!/^[A-Za-z0-9][A-Za-z0-9 ._-]{0,31}$/.test(text) || win.d.machines.some(x => x.name === text)); width: 220; value: vm.m.name; wrong: bad; onSent: if (!bad && text !== vm.m.name) { hall.open = ""; Emu.run("rename", vm.m.name, text); } } }
                        SetRow { visible: !vm.droid; title: "Bigger disk"; note: `${vm.m.disk} GB at most now. Inside, let the last partition grow afterwards`
                            Row { spacing: 8; Repeater { model: [32, 128]; Btn { required property int modelData; icon: "add"; word: modelData + " GB"; onClicked: Emu.run("grow", vm.m.name, vm.m.disk + modelData) } } } }
                        SetRow { title: "States to go back to"; note: win.d.cheap ? "A copy takes room only for what changes later" : "Needs btrfs or XFS, so copies do not double the room"
                            Row { visible: win.d.cheap === true; spacing: 8
                                Btn { visible: !vm.droid; icon: "content_copy"; word: "Second machine"; onClicked: { let n = 2; while (win.d.machines.some(x => x.name === `${vm.m.name} ${n}`)) n++; Emu.run("copy", vm.m.name, `${vm.m.name} ${n}`); } }
                                Btn { icon: "bookmark_add"; word: "Keep this state"; onClicked: Emu.run("save", vm.m.name) } } }
                        Repeater {
                            model: vm.m.saves
                            SetRow { required property var modelData; title: Qt.formatDateTime(new Date(modelData * 1000), "d MMM yyyy, HH:mm"); note: "Going back drops everything since then"
                                Row { spacing: 8
                                    HoldButton { implicitHeight: 38; icon: "history"; word: "Hold to go back"; onHeld: { fill = 0; Emu.run("back", vm.m.name, String(modelData)); } }
                                    HoldButton { implicitHeight: 38; icon: "delete"; word: "Hold to delete"; onHeld: { fill = 0; Emu.run("forget", vm.m.name, String(modelData)); } } } }
                        }
                        SetRow { visible: Emu.virt.installed && !vm.droid; title: "In virt-manager"; note: vm.m.shared ? "It is there under QEMU/KVM User session" : "Shows this machine there too, with the same disk"
                            Btn { icon: vm.m.shared ? "refresh" : "dns"; word: vm.m.shared ? "Update" : "Show it there"; onClicked: Emu.run("share", vm.m.name) } }
                        SetRow { title: "Remove this machine"; note: "Goes to the Trash with its disk, " + win.human(vm.m.used); HoldButton { implicitHeight: 38; icon: "delete"; word: "Hold to remove"; onHeld: { fill = 0; Emu.run("trash", vm.m.name); } } }
                    }
                }
            }
            Column {
                anchors.centerIn: parent; spacing: 24
                visible: Emu.ready && win.d.machines.length === 0
                Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 110 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No machines yet"; bold: true; font.pixelSize: Theme.px(18) }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; implicitHeight: 42; radius: 21; main: true; icon: "add"; word: "New machine"; onClicked: win.page = 1 }
            }
        }
    }

    Component {
        id: fresh
        Flickable {
            id: flick
            clip: true; contentHeight: form.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            readonly property var kind: win.kinds.find(k => k.id === win.plan.kind)
            readonly property bool droid: win.plan.kind === "android"
            readonly property var version: Emu.droid.versions.find(v => v.id === win.plan.api) ?? null
            readonly property bool toLoad: droid && (version?.size ?? 1) > 0
            readonly property bool taken: win.d.machines.some(m => m.name === win.plan.name)
            readonly property bool named: /^[A-Za-z0-9][A-Za-z0-9 ._-]{0,31}$/.test(win.plan.name)
            function pick(k) { win.set({ kind: k.id, name: k.name, ram: Math.min(k.ram, win.most), disk: k.disk, cpus: Math.max(2, Math.floor(win.d.cpus / 6) * 2) }); }
            Column {
                id: form
                width: flick.width; spacing: 14
                Row {
                    spacing: 10
                    Repeater {
                        model: win.kinds
                        Rectangle {
                            id: kind
                            required property var modelData
                            required property int index
                            readonly property bool on: win.plan.kind === modelData.id
                            width: (form.width - 40) / 5; height: 84; radius: on ? 30 : 20
                            color: on ? Theme.accent : Theme.card
                            Behavior on radius { Anim {} } Behavior on color { CAnim {} }
                            Enter { of: kind; order: kind.index }
                            Column {
                                anchors.centerIn: parent; spacing: 6
                                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: kind.modelData.icon; size: 26; color: kind.on ? Theme.accentText : Theme.variant }
                                Label { anchors.horizontalCenter: parent.horizontalCenter; text: kind.modelData.name; bold: kind.on; color: kind.on ? Theme.accentText : Theme.text }
                            }
                            StateLayer { onClicked: flick.pick(kind.modelData) }
                        }
                    }
                }
                Note { visible: flick.droid && Emu.droid.error !== ""; words: Emu.droid.error; Btn { icon: "refresh"; word: "Try again"; onClicked: Emu.versions() } }
                Group {
                    visible: flick.droid
                    title: "Version"
                    Repeater {
                        model: Emu.droid.versions
                        Item {
                            id: ver
                            required property var modelData
                            readonly property bool on: win.plan.api === modelData.id
                            width: parent.width; height: 62
                            Rectangle { x: 18; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: "transparent"; border { width: 2; color: ver.on ? Theme.accent : Theme.dim }
                                Rectangle { anchors.centerIn: parent; width: ver.on ? 10 : 0; height: width; radius: 5; color: Theme.accent; Behavior on width { Anim { type: Anim.FastSpatial } } } }
                            Column { x: 52; width: parent.width - 180; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Label { text: ver.modelData.name; font.pixelSize: Theme.px(14) }
                                Label { width: parent.width; elide: Text.ElideRight; text: ver.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                            Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: ver.modelData.size ? win.human(ver.modelData.size) : "Here already"; color: Theme.dim }
                            StateLayer { enabled: !Emu.loading; onClicked: win.set({ api: ver.modelData.id }) }
                        }
                    }
                }
                Group {
                    visible: flick.droid
                    title: "Good to know"
                    SetRow { title: "Apps for ARM phones"; note: "They run too, through Google's own translator. Some banking apps and games still refuse an emulator" }
                    SetRow { title: "adb"; note: "Works as soon as it runs, without a question. Android Studio and Flutter see it too" }
                    SetRow { visible: flick.toLoad; title: "I accept Google's terms for the Android SDK"; note: "The emulator and Android come straight from Google, into " + Emu.droid.sdk.replace(/^\/home\/[^/]+/, "~")
                        Row { spacing: 12; Btn { icon: "open_in_new"; word: "Read them"; onClicked: Qt.openUrlExternally("https://developer.android.com/studio/terms") } Toggle { anchors.verticalCenter: parent.verticalCenter; on: win.agreed; onToggled: win.agreed = !win.agreed } } }
                }
                Group {
                    visible: !flick.droid
                    title: "Disc"
                    SetRow {
                        visible: !win.d.isos.some(i => i.kind !== "drivers")
                        title: "No ISO files found"; note: "Download one and leave it in Downloads. It shows up here by itself"
                        Btn { icon: "download"; word: `Get ${flick.kind.name}`; onClicked: Qt.openUrlExternally(flick.kind.link) }
                    }
                    Repeater {
                        model: win.d.isos.filter(i => i.kind !== "drivers").slice(0, 6)
                        Item {
                            id: disc
                            required property var modelData
                            readonly property bool on: win.plan.iso === modelData.path
                            width: parent.width; height: 50
                            Rectangle { x: 18; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: "transparent"; border { width: 2; color: disc.on ? Theme.accent : Theme.dim }
                                Rectangle { anchors.centerIn: parent; width: disc.on ? 10 : 0; height: width; radius: 5; color: Theme.accent; Behavior on width { Anim { type: Anim.FastSpatial } } } }
                            Label { x: 52; width: parent.width - 160; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter; text: disc.modelData.name; font.pixelSize: Theme.px(14) }
                            Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: win.human(disc.modelData.size); color: Theme.dim }
                            StateLayer { onClicked: { const k = win.kinds.find(k => k.id === disc.modelData.kind); if (k && k.id !== win.plan.kind) flick.pick(k); win.set({ iso: disc.modelData.path }); } }
                        }
                    }
                }
                Row {
                    visible: !flick.droid
                    spacing: 12
                    Btn { icon: "folder_open"; word: "Another file"; onClicked: { isoAsk.to = ""; isoAsk.open(); } }
                    Label { anchors.verticalCenter: parent.verticalCenter; visible: win.plan.iso !== "" && !win.d.isos.slice(0, 7).some(i => i.path === win.plan.iso); text: win.plan.iso.split("/").pop(); color: Theme.accent }
                }
                Group {
                    title: "Machine"
                    SetRow { title: "Name"; note: flick.taken ? "There is already one with this name" : flick.named ? "" : "Use letters, numbers and spaces"; Field { width: 260; value: win.plan.name; wrong: flick.taken || !flick.named; onTextChanged: if (text !== win.plan.name && text !== "") win.set({ name: text }) } }
                    Dial { title: "Memory"; unit: "GB"; from: 2; to: win.most; value: win.plan.ram; onMoved: v => win.set({ ram: v }) }
                    Dial { title: "Processor"; unit: "threads"; from: 2; to: win.d.cpus; step: 2; value: win.plan.cpus; onMoved: v => win.set({ cpus: v }) }
                    Dial { title: "Disk, at most"; unit: "GB"; from: 16; to: Math.min(1000, Math.max(64, Math.floor(win.d.room / 1073741824 / 8) * 8)); step: 8; value: win.plan.disk; onMoved: v => win.set({ disk: v }) }
                    SetRow { visible: flick.droid; title: "Tablet"; note: "A wide screen instead of a phone"; Toggle { on: win.plan.tablet; onToggled: win.set({ tablet: !win.plan.tablet }) } }
                    SetRow { visible: flick.droid && (Emu.droid.cards ?? []).length > 0; title: "Drawn by"; note: "The graphics card that draws its games. The fast one uses more power"
                        Chips { width: 300; value: win.plan.card ?? "auto"; options: win.cards; onPicked: v => win.set({ card: v }) } }
                    SetRow { visible: !flick.droid; title: "Real graphics card"; note: win.gpu.state === "ready" ? win.gpu.name + " goes to this machine while it runs" : win.gpu.state === "none" ? win.gpu.why : "Optional, for games. Set it aside on the Graphics card page first"; Toggle { enabled: win.gpu.state === "ready"; on: win.plan.gpu; onToggled: win.set({ gpu: !win.plan.gpu }) } }
                }
                Rectangle {
                    visible: Emu.loading
                    width: parent.width; height: 78; radius: 24; color: Theme.card
                    readonly property real part: Emu.load.total > 0 ? Emu.load.got / Emu.load.total : 0
                    Label { x: 20; y: 16; text: Emu.load.word; font.pixelSize: Theme.px(14) }
                    Label { anchors { right: parent.right; rightMargin: 20 } y: 16; color: Theme.dim; text: Emu.load.total > 0 ? `${win.human(Emu.load.got)} of ${win.human(Emu.load.total)}` : "" }
                    Rectangle { x: 20; y: 50; width: parent.width - 40; height: 10; radius: 5; color: Theme.surface; Rectangle { width: Math.max(10, parent.width * parent.parent.part); height: 10; radius: 5; color: Theme.accent; Behavior on width { Anim {} } } }
                }
                Row {
                    anchors.right: parent.right; spacing: 14
                    Label { anchors.verticalCenter: parent.verticalCenter; color: Emu.error ? Theme.critical : Theme.dim; text: Emu.error || (flick.droid ? (Emu.loading ? "You can close this window. It goes on" : flick.toLoad && !win.agreed ? "Accept the terms first" : "The disk file grows as it fills up") : win.plan.iso ? "The disk file grows as it fills up" : "Choose a disc first") }
                    Btn { visible: Emu.loading; implicitHeight: 46; radius: 23; icon: "close"; word: "Stop"; onClicked: Emu.unfetch() }
                    Btn { visible: !Emu.loading; implicitHeight: 46; radius: 23; main: true; icon: flick.toLoad ? "download" : "stadia_controller"; word: flick.toLoad ? "Download and create" : "Create and start"; opacity: enabled ? 1 : 0.45; enabled: flick.droid ? !!flick.version && (win.agreed || !flick.toLoad) && flick.named && !flick.taken && !Emu.busy : win.plan.iso !== "" && flick.named && !flick.taken && !Emu.busy && win.d.missing.length === 0
                        onClicked: if (flick.toLoad) Emu.fetch(win.plan.name, win.plan); else Emu.run("create", win.plan.name, win.plan) }
                }
            }
        }
    }

    Component {
        id: card
        Flickable {
            clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: parent.width; spacing: 14
                Note { visible: Emu.error !== ""; words: Emu.error }
                Rectangle {
                    width: parent.width; height: 116; radius: 28; color: Theme.card
                    Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 66; height: 66; radius: win.gpu.state === "ready" ? 33 : 22; color: win.gpu.state === "ready" ? Theme.accent : Theme.selected
                        Icon { anchors.centerIn: parent; text: "view_in_ar"; size: 32; color: win.gpu.state === "ready" ? Theme.accentText : Theme.selectedText } }
                    Column {
                        x: 112; width: parent.width - 134; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Label { width: parent.width; elide: Text.ElideRight; text: win.gpu.name || "No second graphics card"; bold: true; font.pixelSize: Theme.px(19) }
                        Label { width: parent.width; wrapMode: Text.WordWrap; color: win.gpu.state === "ready" ? Theme.accent : Theme.dim
                            text: win.gpu.state === "ready" ? (win.gpu.planned ? "Set aside for machines" : "Set aside until the next restart") : win.gpu.why || (win.gpu.planned ? "Goes to machines after the next restart" : "Used by Linux") }
                    }
                }
                Note { visible: win.gpu.planned && win.gpu.state === "linux" || !win.gpu.planned && win.gpu.state === "ready"; tone: Theme.accent; icon: "restart_alt"; words: "Saved. It counts from the next restart"
                    Btn { main: true; icon: "restart_alt"; word: "Restart now"; onClicked: Quickshell.execDetached(["systemctl", "reboot"]) } }
                Group {
                    title: "Android"
                    SetRow { title: "Uses your graphics card without setting it aside"; note: "Google's emulator draws every game on a card of this computer" + ((Emu.droid.cards ?? []).length ? ". Pick which one in the options of the machine" : "") + ". Handing a whole card to Android does not work: it has no drivers for NVIDIA or other cards of a computer" }
                }
                Group {
                    visible: win.gpu.state === "linux" || win.gpu.state === "ready"
                    title: "What changes"
                    Repeater {
                        model: [["sports_esports", "Games and apps on Linux run on the " + (win.gpu.other ?? "other card") + " while the card is set aside"],
                            ["tv", "The HDMI port belongs to the card. Plug in a monitor and the machine shows up there, at full speed"],
                            ["laptop", "Without a monitor you still get a normal window, but the card can not draw into it"],
                            ["undo", "Give it back here at any time. If the screen stays black, add ararya_nogpu to the kernel line at start-up"]]
                        Item {
                            required property var modelData
                            width: parent.width; height: Math.max(48, t.implicitHeight + 20)
                            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[0]; size: 20; color: Theme.accent }
                            Label { id: t; x: 54; width: parent.width - 74; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; text: parent.modelData[1]; color: Theme.variant }
                        }
                    }
                }
                Row {
                    visible: win.gpu.state === "linux" || win.gpu.state === "ready"
                    anchors.right: parent.right
                    Btn { implicitHeight: 46; radius: 23; main: !win.gpu.planned; icon: win.gpu.planned ? "undo" : "lock_open"; word: win.gpu.planned ? "Give it back to Linux" : "Set it aside for machines"; opacity: Emu.busy ? 0.5 : 1; onClicked: Emu.card(!win.gpu.planned) }
                }
            }
        }
    }

    Component {
        id: hands
        Flickable {
            clip: true; contentHeight: pile.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Timer { running: true; repeat: true; triggeredOnStart: true; interval: 2000; onTriggered: Emu.controls() }
            Column {
                id: pile
                width: parent.width; spacing: 14
                readonly property var on: win.d.machines.find(m => m.kind === "android" && m.booted && !m.paused) ?? null
                Rectangle {
                    width: parent.width; height: 116; radius: 28; color: Theme.card
                    readonly property var pad: Emu.pads.pads[0] ?? null
                    Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 66; height: 66; radius: parent.pad ? 33 : 22; color: parent.pad ? Theme.accent : Theme.selected; Behavior on radius { Anim {} }
                        Icon { anchors.centerIn: parent; text: parent.parent.pad ? "stadia_controller" : "keyboard"; size: 32; color: parent.parent.pad ? Theme.accentText : Theme.selectedText } }
                    Column {
                        x: 112; width: parent.width - 160 - (go.visible ? go.width : 0); anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Label { width: parent.width; elide: Text.ElideRight; text: parent.parent.pad ? parent.parent.pad.name : "Keyboard and mouse"; bold: true; font.pixelSize: Theme.px(19) }
                        Label { width: parent.width; wrapMode: Text.WordWrap; color: Theme.dim; text: parent.parent.pad && !parent.parent.pad.open ? "It is there, but this user may not read it. Plug it in again" : "They become fingers on the screen of Android. " + (pile.on ? "F10 moves the buttons, F12 leaves" : "Start an Android machine to play") }
                    }
                    Btn { id: go; visible: !!pile.on; anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } implicitHeight: 46; radius: 23; main: true; icon: Shell.pads ? "stop" : "play_arrow"; word: Shell.pads ? "Stop" : "Play"; onClicked: Shell.pads = Shell.pads ? "" : pile.on.name }
                }
                Group {
                    title: "Layouts"
                    Repeater {
                        model: Emu.pads.layouts
                        SetRow {
                            id: lay
                            required property var modelData
                            title: modelData.name; note: modelData.note || (modelData.items.length === 1 ? "One button" : modelData.items.length + " buttons")
                            Label { anchors.verticalCenter: parent.verticalCenter; visible: lay.modelData.changed; text: "Yours now"; color: Theme.accent; font.pixelSize: Theme.px(12) }
                            HoldButton { visible: lay.modelData.own || lay.modelData.changed; implicitHeight: 38; icon: lay.modelData.own ? "delete" : "history"; word: lay.modelData.own ? "Hold to delete" : "Hold to put back"; onHeld: { fill = 0; Emu.unpad(lay.modelData.id); } }
                        }
                    }
                }
                Label { width: parent.width; leftPadding: 18; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Each game remembers the layout you used last. Games place their buttons differently, so move them once with F10. Some online games do not allow keyboards or emulators and may block an account, so look at their rules first" }
            }
        }
    }

    // the usual window for QEMU, for people who want every setting
    Component {
        id: virt
        Flickable {
            id: room
            clip: true; contentHeight: all.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            readonly property var v: Emu.virt
            Timer { running: true; repeat: true; triggeredOnStart: true; interval: 3000; onTriggered: Emu.look() }
            Column {
                id: all
                width: parent.width; spacing: 14
                Note { visible: Emu.error !== ""; words: Emu.error }
                Rectangle {
                    width: parent.width; height: 116; radius: 28; color: Theme.card
                    Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 66; height: 66; radius: room.v.ready ? 33 : 22; color: room.v.ready ? Theme.accent : Theme.selected
                        Behavior on radius { Anim {} } Behavior on color { CAnim {} }
                        Icon { anchors.centerIn: parent; text: "dns"; size: 32; color: room.v.ready ? Theme.accentText : Theme.selectedText } }
                    Column {
                        x: 112; width: parent.width - 160 - open.width; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Label { width: parent.width; elide: Text.ElideRight; text: "virt-manager"; bold: true; font.pixelSize: Theme.px(19) }
                        Label { width: parent.width; wrapMode: Text.WordWrap; color: room.v.ready ? Theme.accent : Theme.dim; text: room.v.ready ? "Ready" : room.v.installed ? "Installed, but not everything is on yet" : "The usual window for QEMU, with every setting there is. Its machines run next to yours" }
                    }
                    Btn { id: open; anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } implicitHeight: 46; radius: 23; main: true
                        icon: room.v.ready ? "open_in_new" : "download"; word: room.v.ready ? "Open" : room.v.installed ? "Finish setup" : "Set it up"
                        onClicked: if (room.v.ready) Quickshell.execDetached(["virt-manager", "-c", "qemu:///system"]); else Emu.setup("setup") }
                }
                Group {
                    title: "What it needs"
                    Repeater {
                        model: room.v.steps
                        SetRow { required property var modelData; title: modelData.name; note: modelData.note
                            Icon { text: modelData.ok ? "check_circle" : "radio_button_unchecked"; filled: modelData.ok; size: 22; color: modelData.ok ? Theme.accent : Theme.dim } }
                    }
                }
                Group {
                    visible: room.v.installed
                    title: "Access"
                    SetRow { title: "Without a password"; note: "Any program you run can then manage machines, and through them your whole computer. Off is safer"
                        Toggle { on: room.v.group; onToggled: Emu.setup(on ? "ask" : "trust") } }
                    SetRow { title: "Turn it off"; note: "Stops the service and its network. Machines and packages stay"; Btn { visible: room.v.ready; icon: "power_settings_new"; word: "Turn off"; onClicked: Emu.setup("off") } }
                }
                Label { width: parent.width; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12)
                    text: room.v.installed ? "To see a machine of yours there, open its settings on the Machines page and press \"Show it there\". Run it in one place at a time." : "You see below what is installed, and give your password once." }
            }
        }
    }
}
