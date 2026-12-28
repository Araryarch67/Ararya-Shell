import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// One way to open files: what it is, what it would fetch, and the button that turns it on
Rectangle {
    id: root
    property string way
    property bool wide: false              // shows what turning it on means
    property bool fixed: false             // always wide, as on the page of a file
    property string api: ""                // the Android a file asks for
    readonly property var kind: Ways.list.find(w => w.id === way) ?? Ways.list[0]
    readonly property var d: Ways.info.ways[way] ?? ({ on: false, gets: [], needs: [], trouble: "", phones: 0 })
    readonly property bool on: d.on
    readonly property bool busy: Ways.busy(way)
    readonly property var going: Ways.going(way)
    readonly property bool google: way === "android" && !d.phones
    readonly property var vers: Ways.google?.versions ?? []
    readonly property var ver: vers.find(v => v.id === picked) ?? null
    property string picked: ""
    property bool agreed: false
    readonly property var gets: google ? (ver && !ver.have ? [{ what: `${ver.name}, and the emulator it runs in`, source: "Google", size: ver.size }] : []) : d.gets
    readonly property real total: gets.reduce((n, g) => n + (g.size || 0), 0)
    readonly property bool open: (fixed || wide) && !on || busy
    width: parent?.width ?? 0; height: 76 + (open ? more.height + 18 : 0); radius: 24; color: Theme.card; clip: true
    Behavior on height { Anim { type: Anim.Decel; duration: 240 * Config.speed } }
    onVersChanged: if (!picked && vers.length) picked = vers.some(v => v.id === api) ? api : vers[0].id
    onOpenChanged: if (open && google) Ways.versions()
    Component.onCompleted: { Ways.shown++; if (open && google) Ways.versions(); }
    Component.onDestruction: Ways.shown--

    Item {
        width: parent.width; height: 76
        StateLayer { visible: !root.fixed && !root.on && !root.busy; radius: 24; onClicked: root.wide = !root.wide }
        Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; radius: root.on ? 23 : 16; color: root.on ? Theme.accent : Theme.selected; Behavior on radius { Anim { type: Anim.FastSpatial } } Behavior on color { CAnim {} }
            Icon { anchors.centerIn: parent; text: root.kind.icon; size: 23; filled: true; color: root.on ? Theme.accentText : Theme.selectedText } }
        Column {
            x: 78; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 78 - side.width - 32; spacing: 3
            Row { spacing: 8
                Label { text: root.kind.name; bold: true; font.pixelSize: Theme.px(15) }
                Label { anchors.verticalCenter: parent.verticalCenter; text: root.kind.ext; color: Theme.dim; font { family: Config.s.termFont; pixelSize: Theme.px(12) } } }
            Label { width: parent.width; elide: Text.ElideRight; text: root.kind.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Row {
            id: side
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 10
            Label { anchors.verticalCenter: parent.verticalCenter; visible: !root.fixed && !root.busy; text: root.on ? "On" : "Off"; color: root.on ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(12) }
            Toggle { visible: !root.fixed && !root.busy && Ways.known; anchors.verticalCenter: parent.verticalCenter; on: root.on; onToggled: if (root.on) Ways.off(root.way); else root.wide = !root.wide }
            Icon { visible: root.busy; anchors.verticalCenter: parent.verticalCenter; text: "hourglass_top"; size: 22; color: Theme.accent }
        }
    }
    Column {
        id: more
        x: 18; y: 76; width: parent.width - 36; spacing: 12; visible: root.open
        // what would come, from where, and how much
        Column {
            width: parent.width; spacing: 6; visible: !root.busy
            Label { text: root.gets.length ? "Turning it on fetches" : root.google && !root.ver ? (Ways.google?.error || "Asking Google for its versions") : "Everything it needs is here already"; color: Theme.variant; font.pixelSize: Theme.px(13) }
            Repeater {
                model: root.gets
                Item {
                    id: thing
                    required property var modelData
                    width: more.width; height: what.implicitHeight
                    Icon { text: "download"; size: 17; color: Theme.accent }
                    Label { id: what; x: 26; width: parent.width - 26 - size.width - 12; wrapMode: Text.WordWrap; font.pixelSize: Theme.px(13); text: `${thing.modelData.what}, from ${thing.modelData.source}` }
                    Label { id: size; anchors.right: parent.right; color: Theme.dim; font.pixelSize: Theme.px(13); text: thing.modelData.size ? "about " + Files.size(thing.modelData.size) : "" }
                }
            }
        }
        Chips { visible: root.google && !root.busy && root.vers.length > 1; width: parent.width; value: root.picked; options: root.vers.map(v => ({ name: v.name, value: v.id })); onPicked: v => root.picked = v }
        Item {
            visible: root.google && !root.busy; width: parent.width; height: 40
            Label { anchors { left: parent.left; right: terms.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: "I accept Google's terms for the Android SDK"; font.pixelSize: Theme.px(13) }
            Row { id: terms; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 10
                Btn { icon: "open_in_new"; word: "Read them"; onClicked: Qt.openUrlExternally("https://developer.android.com/studio/terms") }
                Toggle { anchors.verticalCenter: parent.verticalCenter; on: root.agreed; onToggled: root.agreed = !root.agreed } }
        }
        Label { visible: root.way === "mac" && !root.busy; width: parent.width; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Darling is young: commands from macOS work well, most apps with windows do not open yet. It is packed by volunteers, and a part of it runs as root. You see what it does before it is installed" }
        Label { visible: text !== "" && !root.busy; width: parent.width; wrapMode: Text.WordWrap; color: Theme.critical; font.pixelSize: Theme.px(13); text: Ways.trouble[root.way] || ({ multilib: "Games need the 32-bit packages of Arch, which are off", helper: "The AUR needs yay or paru, which are not here", arch: "Darling comes from the AUR, which only Arch and its relatives have", kvm: "Android needs virtualization, which is off or missing here. It can often be turned on in the BIOS" })[root.d.trouble] || (Ways.now["way-" + root.way]?.step === "failed" ? Ways.now["way-" + root.way].words : "") }
        // how far it is
        Label { visible: root.busy; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.px(13); text: root.going ? root.going.words + (root.going.total ? `  \u00b7  ${Files.size(root.going.got)} of ${Files.size(root.going.total)}` : "") : Jobs.has("runner-" + root.way) ? "Getting its packages" : "One moment" }
        Rectangle {
            id: rail
            readonly property real part: root.going?.step === "fetch" ? root.going.part_done ?? -1 : -1
            visible: root.busy; width: parent.width; height: 6; radius: 3; color: Theme.surface; clip: true
            Rectangle {
                id: train
                height: 6; radius: 3; color: Theme.accent; width: rail.part >= 0 ? parent.width * rail.part : parent.width * 0.3
                SequentialAnimation on x { running: rail.visible && rail.part < 0 && !Config.calm; loops: Animation.Infinite; onStopped: train.x = 0
                    NumberAnimation { from: -rail.width * 0.3; to: rail.width; duration: 1500; easing.type: Easing.InOutQuad } }
            }
        }
        Row {
            spacing: 10
            Btn {
                visible: !root.busy && root.d.trouble !== "multilib"; implicitHeight: 42; radius: 21; main: true
                enabled: !root.d.trouble && Ways.known && (!root.google || root.agreed && !!root.ver); opacity: enabled ? 1 : 0.5
                icon: root.gets.length ? "download" : "power_settings_new"; word: root.total ? `Get ${Files.size(root.total)} and turn on` : "Turn on"
                onClicked: Ways.turn(root.way, root.way === "android" ? { accept: root.agreed, api: root.picked } : {})
            }
            Btn { visible: !root.busy && root.d.trouble === "multilib"; implicitHeight: 42; radius: 21; main: true; icon: "handyman"; word: "Turn them on in Ararya Game"; onClicked: Shell.game = true }
            Btn { visible: !root.busy && !root.fixed; implicitHeight: 42; radius: 21; word: "Not now"; onClicked: root.wide = false }
            Btn { visible: !!root.going; implicitHeight: 42; radius: 21; icon: "stop"; word: "Stop"; onClicked: Ways.stop(root.way) }
        }
    }
}
