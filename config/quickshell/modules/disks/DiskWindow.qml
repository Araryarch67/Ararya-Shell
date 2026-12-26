import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Ararya Disks: see and change partitions. Changes are collected in a plan first.
FloatingWindow {
    id: win
    title: "Ararya Disks"
    color: Theme.base
    property size fit: Shell.room(1000, 660)
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit
    onClosed: Shell.disks = false
    Component.onCompleted: { Disks.refresh(); Cleaner.refresh(); }
    Timer { running: !Disks.running; interval: 3000; repeat: true; onTriggered: Disks.refresh() }

    property string chosen: ""
    property string form: ""          // format or create
    property string fs: "ext4"
    property string label: ""
    property real amount: 0            // sectors for a new partition
    property bool review: false
    property bool tidy: Shell.diskClean     // the page Clean up
    readonly property var disk: Disks.disk
    readonly property var part: Disks.view.find(p => p.key === chosen) ?? null
    readonly property bool lone: disk?.table !== "gpt"
    readonly property var host: part && part.kind === "part" && !lone && !part.lock && !part.fresh ? Disks.host(part) : null
    readonly property real room: part && part.kind === "part" && part.grows && !part.fresh && !disk.fixed ? Disks.reach(part) - part.size : 0
    readonly property var labels: ({ btrfs: "Btrfs", ext4: "Ext4", xfs: "XFS", fat32: "FAT32", exfat: "exFAT", ntfs: "NTFS" })
    readonly property var uses: ({ btrfs: "Linux, with snapshots and compression", ext4: "Linux, simple and dependable", xfs: "Linux, for large files", fat32: "Works everywhere, files up to 4 GB", exfat: "USB sticks shared with Windows and Mac", ntfs: "Windows" })
    // what can be opened as it is, where that is, and what needs a password first
    readonly property bool usable: part?.kind === "part" && !part.fresh && !part.changed && !!part.fs && !part.esp && !/swap|LUKS|BitLocker|LVM|raid|zfs/i.test(part.fs)
    readonly property bool sealed: part?.kind === "part" && !part.fresh && !part.changed && !part.lock && /LUKS|BitLocker/i.test(part.fs)
    readonly property string at: part?.mounts?.includes("/") ? "/" : part?.mounts?.[0] ?? ""
    property bool typing: false
    Connections { target: Disks; function onOpened(at) { win.typing = false; Quickshell.execDetached(["xdg-open", at]); } }
    onChosenChanged: { form = ""; typing = false; }
    onPartChanged: if (!part && chosen) Qt.callLater(() => { if (!win.part) win.chosen = ""; })
    // a stick or card is for carrying things to other computers
    readonly property string best: { const l = disk?.removable ? ["exfat", "fat32", "ext4"] : ["ext4", "btrfs", "xfs"]; return l.find(f => Disks.make.includes(f)) ?? Disks.make[0] ?? ""; }
    readonly property string about: {
        const p = part, t = (p?.label ?? "").toLowerCase();
        if (!p || p.kind !== "part" || p.fresh) return "";
        if (p.esp) return "The computer needs this small one to start. Leave it as it is.";
        if (p.mounts?.includes("/")) return "Your system and your files are in here.";
        if (/swap/i.test(p.fs)) return "Extra memory for when the computer runs out of it.";
        if (/microsoft reserved/.test(t)) return "Windows keeps this for itself. Leave it if you still use Windows.";
        if (/recovery|winre|oem/.test(t)) return "For repairing the system that came with the computer. Leave it unless you are sure.";
        if (/BitLocker/i.test(p.fs)) return "Locked by Windows (BitLocker). It opens with your recovery key or password.";
        if (/LUKS/i.test(p.fs)) return "Encrypted. It opens with its password.";
        if (p.fs === "ntfs") return "Files from Windows. Mount it to open them here.";
        if (!p.fs) return "Nothing readable is in here. Format it to use it.";
        return p.lock ? "" : p.mounts?.length ? "Open and ready to use." : "Mount it to see what is inside.";
    }
    function start(what) { if (!Disks.make.length) return; fs = best; label = ""; amount = part.size; form = what; }
    function plan() {
        if (form === "format") Disks.add([{ do: "format", n: part.n, fs, label, was: Disks.name(part) }]);
        else Disks.add([{ do: "create", start: part.start, size: Math.min(part.size, Math.max(8 * 2048, Math.round(amount / 2048) * 2048)), fs, label }]);
        form = ""; chosen = "";
    }
    function words(o) {
        if (o.do === "delete") return `Delete ${o.was} (${Disks.human(o.had)})`;
        if (o.do === "format") return `Format ${o.was} as ${labels[o.fs]}${o.label ? `, named ${o.label}` : ""}`;
        if (o.do === "create") return `Create ${o.label || "a partition"}, ${Disks.human(o.size)} ${labels[o.fs]}`;
        return `Grow ${o.was} from ${Disks.human(o.had)} to ${Disks.human(o.size)}`;
    }
    readonly property var erased: Disks.ops.filter(o => o.do === "delete" || o.do === "format").map(o => o.was)

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: ev => nav.press(ev)
        Keys.onReleased: ev => nav.release(ev)
        Keys.onEscapePressed: { if (win.review && !Disks.running) { win.review = false; if (Disks.finished || Disks.error) Disks.clear(); } else if (win.form) win.form = ""; else if (!win.review) Shell.disks = false; }

        // disks
        Row {
            x: 24; y: 24; spacing: 10
            Logo { size: 20 }
            Label { text: "Ararya Disks"; bold: true; font.pixelSize: Theme.px(17); height: 24; verticalAlignment: Text.AlignVCenter }
        }
        Column {
            x: 14; y: 72; width: 196; spacing: 8
            Repeater {
                model: Disks.disks
                Rectangle {
                    id: one
                    required property var modelData
                    required property int index
                    readonly property bool on: !win.tidy && modelData.path === Disks.path
                    Enter { of: one; order: one.index; dx: -30; dy: 0; zoom: 1 }
                    width: 196; height: 64; radius: on ? 24 : 16
                    color: on ? Theme.selected : Theme.card
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: one.modelData.removable ? "usb" : "hard_drive"; size: 22; filled: one.on; color: one.on ? Theme.selectedText : Theme.variant }
                    Column {
                        x: 48; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                        Label { width: parent.width; elide: Text.ElideRight; text: one.modelData.name; bold: one.on; color: one.on ? Theme.selectedText : Theme.text }
                        Label { text: Disks.human(one.modelData.size); color: one.on ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                    StateLayer { navFirst: one.on; onClicked: { Shell.diskClean = false; win.chosen = ""; Disks.pick(one.modelData.path); } }
                }
            }
        }

        Rectangle {
            id: broom
            anchors { left: parent.left; leftMargin: 14; bottom: parent.bottom; bottomMargin: 20 }
            width: 196; height: 64; radius: win.tidy ? 24 : 16; color: win.tidy ? Theme.selected : Theme.card
            Behavior on radius { Anim { type: Anim.FastSpatial } }
            Behavior on color { CAnim {} }
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "cleaning_services"; size: 22; filled: win.tidy; color: win.tidy ? Theme.selectedText : Theme.variant }
            Column {
                x: 48; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                Label { text: "Clean up"; bold: win.tidy; color: win.tidy ? Theme.selectedText : Theme.text }
                Label { visible: Cleaner.safe.length > 0; text: `${Cleaner.human(Cleaner.sum(Cleaner.safe))} can go`; color: win.tidy ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12) }
            }
            StateLayer { navFirst: win.tidy; onClicked: { win.chosen = ""; Shell.diskClean = true; } }
        }
        Loader { active: win.tidy; x: main.x; y: main.y; width: main.width; height: main.height; sourceComponent: CleanPage {} }

        Item {
            id: main
            visible: !win.tidy
            x: 230; y: 22; width: parent.width - x - 24; height: parent.height - y - 20
            layer.enabled: sheet.p > 0
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: sheet.p }
            Label { text: win.disk?.name ?? "Looking for disks"; bold: true; font.pixelSize: Theme.px(24) }
            Label { y: 34; text: win.disk ? [Disks.human(win.disk.size) + (win.disk.size * 512 >= 1e11 ? ` (sold as ${win.disk.size * 512 >= 9.5e11 ? +(win.disk.size * 512 / 1e12).toFixed(1) + " TB" : Math.round(win.disk.size * 512 / 1e9) + " GB"})` : ""), win.disk.path, ...(win.disk.fixed ? [win.disk.fixed] : [])].join("  \u00b7  ") : ""; color: Theme.dim }
            Rectangle {
                id: well
                visible: !!Disks.state
                anchors.right: parent.right; y: 2; width: wellRow.implicitWidth + 28; height: 36; radius: 18
                color: Disks.state?.ok === false ? Theme.critical : Theme.card
                readonly property color ink: Disks.state?.ok === false ? Theme.base : Theme.text
                Row {
                    id: wellRow; anchors.centerIn: parent; spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; size: 17; text: Disks.state?.ok === false ? "warning" : "favorite"; color: well.ink }
                    Label { anchors.verticalCenter: parent.verticalCenter; color: well.ink; font.pixelSize: Theme.px(12); text: !Disks.state ? "" : [Disks.state.ok ? "Healthy" : Disks.state.word + ". Copy your files somewhere else", Disks.state.warm ? Disks.state.warm + " \u00b0C" : "", Disks.state.hours > 48 ? Math.round(Disks.state.hours / 24) + " days in use" : ""].filter(x => x).join("  \u00b7  ") }
                }
            }
            DiskMap { id: map; y: 68; width: parent.width; height: 132; chosen: win.chosen; onPicked: key => win.chosen = win.chosen === key ? "" : key }

            // the chosen partition
            Rectangle {
                id: card
                y: 216; width: parent.width
                height: win.part ? body.implicitHeight + 32 : 72
                radius: 22; color: Theme.card
                Behavior on height { Anim {} }
                clip: true
                Label { visible: !win.part; anchors.centerIn: parent; text: "Pick a partition or free space above"; color: Theme.dim }
                Column {
                    id: body
                    visible: !!win.part
                    x: 18; y: 16; width: parent.width - 36; spacing: 14
                    Row {
                        spacing: 14
                        Rectangle { width: 44; height: 44; radius: 15; color: Theme.selected; Icon { anchors.centerIn: parent; size: 22; color: Theme.selectedText; text: !win.part ? "" : win.part.kind === "free" ? "add" : win.part.lock ? "lock" : win.part.esp ? "power_settings_new" : "folder" } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Label { text: !win.part ? "" : win.part.kind === "free" ? "Free space" : Disks.name(win.part); bold: true; font.pixelSize: Theme.px(16) }
                            Label {
                                color: Theme.dim; font.pixelSize: Theme.px(12)
                                text: {
                                    const p = win.part;
                                    if (!p) return "";
                                    const bits = [Disks.human(p.size)];
                                    if (p.kind === "part") {
                                        bits.push(p.fs ? win.labels[p.fs] ?? p.fs.toUpperCase().replace("VFAT", "FAT32") : "Not formatted");
                                        if (p.used) bits.push(Disks.human(p.used / 512) + " used");
                                        if (p.fresh) bits.push("planned"); else bits.push(p.path);
                                        if (p.mounts?.length) bits.push("at " + win.at);
                                        if (p.lock && !p.always) bits.push(p.lock);
                                    }
                                    return bits.join("  ·  ");
                                }
                            }
                        }
                    }
                    Label { visible: text !== "" && win.form === ""; width: parent.width; wrapMode: Text.WordWrap; text: win.about; color: Theme.variant; font.pixelSize: Theme.px(13) }
                    Flow {
                        visible: win.form === ""
                        width: parent.width; spacing: 8
                        Btn { visible: win.part?.kind === "free" && !win.disk.fixed; main: true; icon: "add"; word: "New partition"; onClicked: win.start("create") }
                        Btn { visible: win.usable && (win.part.mounts.length > 0 || !win.part.lock || !!win.part.always); icon: win.at ? "folder_open" : "drive_file_move"; word: Disks.hand === win.part?.path ? "One moment..." : win.at ? "Open" : "Mount and open"; onClicked: win.at ? Quickshell.execDetached(["xdg-open", win.at]) : Disks.use("mount", win.part) }
                        Btn { visible: win.usable && win.at !== "" && win.part.mounts.every(m => /^\/(run\/media|media|mnt)\//.test(m)); icon: "eject"; word: "Unmount"; onClicked: Disks.use("unmount", win.part) }
                        Btn { visible: !!win.disk?.removable && Usb.list.some(d => d.path === win.disk.path); icon: "eject"; word: "Eject the whole drive"; onClicked: Usb.eject(Usb.list.find(d => d.path === win.disk.path)) }
                        Btn { visible: win.usable && !!win.part.keeps && !win.disk.removable && (!win.part.lock || !!win.part.always); main: !!win.part?.always; icon: win.part?.always ? "check" : "bolt"; word: win.part?.always ? win.part.always === "ro" ? "At every start, for reading" : "At every start" : "Mount at every start"; onClicked: Disks.use("always", win.part, win.part.always ? "off" : "on") }
                        Btn { visible: win.sealed; icon: "lock_open"; word: "Unlock"; onClicked: { win.typing = !win.typing; if (win.typing) word.take(); } }
                        Btn { visible: win.usable && Disks.dirty && Disks.handOf === win.part?.path; main: true; icon: "visibility"; word: "Open for reading"; onClicked: Disks.use("mount", win.part, "ro") }
                        Btn { visible: win.usable && Disks.dirty && Disks.handOf === win.part?.path && win.part.keeps && !win.disk.removable; icon: "bolt"; word: "At every start, for reading"; onClicked: Disks.use("always", win.part, "ro") }
                        Btn { visible: !!win.host; icon: "merge"; word: win.host ? `Merge into ${Disks.name(win.host)}` : ""
                            onClicked: { const p = win.part, h = win.host; const size = p.start + p.size + (Disks.reach(p) - p.size) - h.start;
                                Disks.add([{ do: "delete", n: p.n, was: Disks.name(p), had: p.size, group: 1 }, { do: "grow", n: h.n, size, was: Disks.name(h), had: h.size, group: 2 }]); win.chosen = h.key; } }
                        Btn { visible: win.room >= 8 * 2048; main: true; icon: "open_in_full"; word: `Grow by ${Disks.human(win.room)}`; onClicked: Disks.add([{ do: "grow", n: win.part.n, size: win.part.size + win.room, was: Disks.name(win.part), had: win.part.size }]) }
                        Btn { visible: win.part?.kind === "part" && !win.part.lock && !win.part.fresh && !!win.disk?.format; icon: "restart_alt"; word: "Format"; onClicked: win.start("format") }
                        Btn { visible: win.part?.kind === "part" && !win.part.lock && !win.part.fresh && !win.disk?.fixed; danger: true; icon: "delete"; word: "Delete"; onClicked: { const p = win.part; Disks.add([{ do: "delete", n: p.n, was: Disks.name(p), had: p.size }]); win.chosen = ""; } }
                        Label { visible: !!win.part?.lock; height: 34; verticalAlignment: Text.AlignVCenter; text: "Can not be erased by accident"; color: Theme.dim }
                    }
                    Field { id: word; visible: win.sealed && win.typing; width: 300; echoMode: TextInput.Password; hint: "Its password, then Enter"; onSent: if (text) { Disks.use("unlock", win.part, "", text); text = ""; } }
                    Label { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Disks.handOf === win.part?.path ? Disks.handError : ""; color: Theme.critical; font.pixelSize: Theme.px(12) }
                    // format or new partition
                    Column {
                        id: sheetForm
                        visible: win.form !== ""
                        width: parent.width; spacing: 12
                        Enter { of: sheetForm; when: win.form !== ""; dy: 18; zoom: 1 }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater { model: Disks.make; Btn { required property string modelData; word: win.labels[modelData]; main: win.fs === modelData; onClicked: win.fs = modelData } }
                        }
                        Label { text: (win.uses[win.fs] ?? "") + (win.fs === win.best ? ". The best choice here" : ""); color: Theme.dim; font.pixelSize: Theme.px(12) }
                        Row {
                            spacing: 8
                            Field { width: 190; hint: "Name (optional)"; value: win.label; wrong: !/^([A-Za-z0-9_][A-Za-z0-9 _-]{0,10})?$/.test(text); onTextChanged: win.label = text }
                            Field { id: gb; visible: win.form === "create"; width: 110; hint: "Size in GB"; value: win.part ? (win.amount / 2097152).toFixed(2).replace(/\.?0+$/, "") : ""; wrong: !(parseFloat(text) > 0 && parseFloat(text) * 2097152 <= (win.part?.size ?? 0) + 21000); onAccepted: t => { if (parseFloat(t) > 0) win.amount = Math.min(win.part.size, parseFloat(t) * 2097152); } }
                            Label { visible: win.form === "create"; height: 34; verticalAlignment: Text.AlignVCenter; text: win.part ? `GB of ${Disks.human(win.part.size)}` : ""; color: Theme.dim }
                        }
                        Row {
                            spacing: 8
                            Btn { main: true; icon: "playlist_add"; word: "Add to plan"
                                onClicked: { if (win.form === "create" && parseFloat(gb.text) > 0) win.amount = Math.min(win.part.size, parseFloat(gb.text) * 2097152); if (/^([A-Za-z0-9_][A-Za-z0-9 _-]{0,10})?$/.test(win.label)) win.plan(); } }
                            Btn { word: "Cancel"; onClicked: win.form = "" }
                        }
                    }
                }
            }

            // plan
            Rectangle {
                id: todo
                anchors.bottom: parent.bottom
                width: parent.width; height: Disks.ops.length ? 58 + steps.height + 12 : 58
                radius: 22; color: Theme.card
                Behavior on height { Anim {} }
                clip: true
                Row {
                    x: 18; height: 58; spacing: 10
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: Disks.ops.length ? "checklist" : "verified_user"; size: 20; color: Theme.accent }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: Disks.ops.length ? `${Disks.ops.length} planned ${Disks.ops.length === 1 ? "change" : "changes"}. Nothing is written yet` : (Disks.note || "No planned changes. The disk is only touched after you confirm") }
                }
                Row {
                    visible: Disks.ops.length > 0
                    anchors { right: parent.right; rightMargin: 12 }
                    y: 12; spacing: 8
                    Btn { icon: "undo"; word: "Undo"; onClicked: Disks.undo() }
                    Btn { main: true; icon: "arrow_forward"; word: "Review"; onClicked: win.review = true }
                }
                Flickable {
                    id: steps
                    y: 56; width: parent.width; height: Math.min(rows.implicitHeight, 96); contentHeight: rows.implicitHeight; clip: true
                    Column {
                        id: rows
                        x: 48; width: parent.width - 66; spacing: 4
                        Repeater { model: Disks.ops; Label { id: row; required property var modelData; required property int index; Enter { of: row; dy: 14; zoom: 1 } text: `${index + 1}.  ${win.words(modelData)}`; color: modelData.do === "delete" || modelData.do === "format" ? Theme.critical : Theme.variant; height: 20 } }
                    }
                }
            }
        }

        // confirm and progress
        Item {
            id: sheet
            anchors.fill: parent
            property real p: win.review ? 1 : 0
            Behavior on p { Anim { type: win.review ? Anim.Spatial : Anim.Effects } }
            property var shown: []
            Connections { target: win; function onReviewChanged() { if (win.review) sheet.shown = Disks.ops; } }
            visible: p > 0.01
            Rectangle { anchors.fill: parent; color: Theme.base; opacity: 0.7 * Math.min(1, sheet.p); MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: w => w.accepted = true } }
            Rectangle {
                anchors.centerIn: parent
                width: 520; height: inner.implicitHeight + 52; radius: 30; color: Theme.card
                opacity: Math.min(1, sheet.p); scale: 0.82 + 0.18 * sheet.p
                transform: Translate { y: 60 * (1 - sheet.p) }
                Behavior on height { Anim {} }
                Column {
                    id: inner
                    x: 26; y: 26; width: parent.width - 52; spacing: 16
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 72; height: 72; radius: 36
                        color: Qt.alpha(sign.color, 0.14)
                        Icon { id: sign; anchors.centerIn: parent; size: 36; filled: true; text: Disks.finished ? "check_circle" : Disks.error ? "error" : Disks.running ? "hourglass_top" : "warning"; color: Disks.finished ? Theme.accent : Disks.running ? Theme.variant : Theme.critical }
                    }
                    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; bold: true; font.pixelSize: Theme.px(20); wrapMode: Text.WordWrap; text: Disks.finished ? "Done" : Disks.error ? "It stopped" : Disks.running ? "Working on it" : win.erased.length ? `${win.erased.filter((x, i, a) => a.indexOf(x) === i).join(" and ")} will be erased` : "Change this disk?" }
                    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: Disks.error ? Theme.critical : Theme.dim; text: Disks.finished ? "The disk is ready to use." : Disks.error ? Disks.error : Disks.running ? "Keep the computer on. Closing this window does not stop it." : `${win.erased.length ? "Everything on it is lost and can not be brought back. " : ""}This happens on ${win.disk?.name ?? "the disk"} (${win.disk?.path ?? ""}). Have a backup of anything important.` }
                    Column {
                        width: parent.width; spacing: 8
                        Repeater {
                            model: sheet.shown
                            Rectangle {
                                id: job
                                required property var modelData
                                required property int index
                                readonly property bool ok: Disks.finished || Disks.step > index
                                readonly property bool now: Disks.running && Disks.step === index
                                width: parent.width; height: Math.max(48, what.implicitHeight + 24); radius: 16
                                color: Qt.alpha(Theme.text, job.now ? 0.09 : 0.05)
                                Behavior on color { CAnim {} }
                                // a square slot, so every icon has the same middle, also while it spins
                                Item {
                                    id: mark
                                    x: 14; width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                                    Icon { anchors.centerIn: parent; size: 22; text: job.ok ? "check_circle" : job.now ? "progress_activity" : "radio_button_unchecked"; filled: job.ok; color: job.ok || job.now ? Theme.accent : Theme.dim }
                                    RotationAnimation on rotation { running: job.now; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onRunningChanged: if (!running) Qt.callLater(() => mark.rotation = 0) }
                                }
                                Label { id: what; anchors { left: mark.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } wrapMode: Text.WordWrap; text: win.words(job.modelData) }
                            }
                        }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                        Btn { visible: !Disks.running; implicitHeight: 46; radius: 23; main: Disks.finished; word: Disks.finished || Disks.error ? "Close" : "Go back"; onClicked: { win.review = false; if (Disks.finished || Disks.error) Disks.clear(); } }
                        HoldButton { visible: !Disks.running && !Disks.finished && !Disks.error; word: win.erased.length ? "Hold to erase and apply" : "Hold to apply"; onHeld: { fill = 0; Disks.apply(); } }
                    }
                }
            }
        }
        Navigator { id: nav; within: win.review ? sheet : parent }
    }
}
