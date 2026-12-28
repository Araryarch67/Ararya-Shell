import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.components

// Daftar font terpasang dengan pencarian; tiap nama memakai fontnya sendiri
Column {
    id: root
    property string key
    property bool mono: false
    property bool open: false        // every name is drawn in its own font, so the list only loads them when asked for
    width: parent?.width ?? 0
    padding: 12
    spacing: 8
    readonly property var all: {
        const seen = {};
        return Qt.fontFamilies().filter(f => {
            if (seen[f] || f.startsWith(".") || /Symbols|Emoji|Dingbats|Propo$/i.test(f)) return false;
            if (root.mono && !/Mono|Code|Nerd Font|Iosevka|Hack|Courier|Consol/i.test(f)) return false;
            return seen[f] = true;
        });
    }
    // fonts worth offering even before they are installed; patched fonts carry a shortened name
    readonly property var extras: [{ name: "Annotation Mono", family: "AnnotationM Nerd Font", pack: "ttf-annotationmono-nerd", file: "AnnotationMono", note: Updates.arch ? "Handwritten, 5 MB from the Arch repositories" : "Handwritten, from Nerd Fonts on GitHub" }]
    readonly property var missing: extras.filter(e => all.indexOf(e.family) < 0)
    property var arrived: []         // installed since the shell started
    function nice(f) { return f.replace(/^AnnotationM (?=Nerd)/, "Annotation Mono "); }
    Process {
        id: look
        command: ["fc-list", ":", "family"]
        stdout: StdioCollector { onStreamFinished: { const have = root.missing.filter(e => text.indexOf(e.family) >= 0).map(e => e.family); if (have.join() !== root.arrived.join()) root.arrived = have; } }
    }
    Timer { running: root.missing.length > 0; interval: 3000; repeat: true; triggeredOnStart: true; onTriggered: look.running = true }
    readonly property var found: all.filter(f => nice(f).toLowerCase().includes(find.text.trim().toLowerCase()))
        .sort((a, b) => (b === Config.s[key]) - (a === Config.s[key]) || a.localeCompare(b))

    Rectangle {
        width: root.width - 24; height: 44; radius: 14
        color: Theme.surface
        Label { x: 14; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: root.nice(Config.s[root.key] ?? ""); font { family: Config.s[root.key] ?? Theme.textFont; pixelSize: 14 } }
        Icon { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 20; color: Theme.dim; rotation: root.open ? 180 : 0; Behavior on rotation { Anim { type: Anim.Effects } } }
        StateLayer { onClicked: { root.open = !root.open; if (root.open) find.forceActiveFocus(); } }
    }
    Rectangle {
        visible: root.open
        width: root.width - 24; height: 38; radius: 19
        color: Theme.surface
        Icon { id: glass; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 17; color: Theme.dim }
        Label { x: 42; anchors.verticalCenter: parent.verticalCenter; visible: find.text === ""; text: "Search fonts"; color: Theme.dim }
        TextInput {
            readonly property bool navStop: true
            id: find
            x: 42; width: parent.width - 58
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText
            font { family: Theme.textFont; pixelSize: Theme.px(13); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
        }
    }
    Repeater {
        model: root.missing
        Rectangle {
            id: offer
            required property var modelData
            readonly property bool here: root.arrived.indexOf(modelData.family) >= 0
            width: root.width - 24; height: 52; radius: 14
            color: Theme.surface
            Label { x: 14; y: 8; text: offer.modelData.name }
            Label { x: 14; y: 28; text: offer.here ? "Installed. Restart the shell to use it" : offer.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
            Btn {
                anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                icon: offer.here ? "refresh" : "download"; word: offer.here ? "Restart" : "Install"
                onClicked: {
                    if (!offer.here) { if (Updates.arch) Jobs.install("Font " + offer.modelData.name, [offer.modelData.pack]); else Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/fonts.py"), "patched", offer.modelData.file]); return; }
                    Config.s[root.key] = offer.modelData.family;
                    Quickshell.execDetached(["sh", "-c", 'sleep 1; exec bash "$1"', "sh", Quickshell.shellPath("scripts/restart.sh")]);
                }
            }
        }
    }
    ListView {
        width: root.width - 24
        height: 190
        visible: root.open; cacheBuffer: 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.open ? root.found : []
        delegate: Rectangle {
            id: item
            required property string modelData
            readonly property bool on: Config.s[root.key] === modelData
            width: ListView.view?.width ?? 0
            height: 38; radius: 12
            color: on ? Theme.selected : "transparent"
            Label { x: 14; width: parent.width - 50; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: root.nice(item.modelData); color: item.on ? Theme.selectedText : Theme.text; font { family: item.modelData; pixelSize: 14 } }
            Icon { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } visible: item.on; text: "check"; size: 17; color: Theme.selectedText }
            StateLayer { onClicked: Config.s[root.key] = item.modelData }
        }
    }
}
