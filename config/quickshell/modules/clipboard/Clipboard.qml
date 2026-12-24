import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Everything that was copied. Type to search, Enter copies it again.
FocusScope {
    id: root
    implicitWidth: 640
    implicitHeight: 34 + 12 + Math.max(180, Math.min(440, list.contentHeight)) + 14 + 46
    property string kind: "all"
    readonly property var kinds: [{ name: "All", value: "all" }, { name: "Text", value: "text" }, { name: "Links", value: "link" }, { name: "Colors", value: "color" }, { name: "Images", value: "image" }, { name: "Pinned", value: "pin" }]
    function sort(i) { return i.kind !== "text" ? "image" : /^https?:\/\/\S+$/i.test(i.text) ? "link" : /^(#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})|(rgb|hsl)a?\([^)]{5,40}\))$/i.test(i.text) ? "color" : "text"; }
    function ago(t) {
        const s = Date.now() / 1000 - t;
        return s < 60 ? "Just now" : s < 3600 ? `${Math.floor(s / 60)} min ago` : s < 86400 ? `${Math.floor(s / 3600)} h ago` : Qt.formatDateTime(new Date(t * 1000), "d MMM");
    }
    // the chosen entry by id: row numbers shift whenever something is copied, pinned or filtered
    property string at: ""
    readonly property int spot: Math.max(0, found.findIndex(i => i.id === at))
    readonly property var now: found[spot]
    onSpotChanged: Qt.callLater(show)
    onFoundChanged: Qt.callLater(show)
    function show() { list.currentIndex = found.length ? spot : -1; }
    function step(d) { at = found[Math.max(0, Math.min(found.length - 1, spot + d))]?.id ?? ""; }
    function pin() { at = now.id; Clips.pin(now.id); }
    function drop() { const id = now.id; at = (found[spot + 1] ?? found[spot - 1])?.id ?? ""; Clips.forget(id); }
    Connections { target: Shell; function onOpenChanged() { if (Shell.open === "clipboard") { input.text = ""; root.kind = "all"; root.at = ""; } } }
    function take(i) { if (!i) return; Clips.copy(i.id); Shell.close(); }
    readonly property var found: {
        const q = input.text.trim().toLowerCase();
        const l = Clips.items.filter(i => (kind === "all" || (kind === "pin" ? i.pin : sort(i) === kind)) && (q === "" || (i.kind === "text" ? i.text.toLowerCase().includes(q) : "image".includes(q))));
        return [...l.filter(i => i.pin), ...l.filter(i => !i.pin)];      // sort() here does not keep the order of equals
    }

    Chips { id: chips; options: root.kinds; value: root.kind; onPicked: v => { root.kind = v; root.at = ""; } }
    IconButton {
        anchors { right: parent.right; verticalCenter: chips.verticalCenter }
        visible: Clips.items.some(i => !i.pin)
        icon: "delete_sweep"; size: 20; tone: Theme.variant
        onClicked: Clips.clear()
    }
    ListView {
        id: list
        property bool fresh: true
        Timer { running: true; interval: 350; onTriggered: list.fresh = false }
        anchors { top: chips.bottom; topMargin: 16; bottom: field.top; bottomMargin: 14; left: parent.left; right: parent.right }
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 0; preferredHighlightEnd: height
        highlight: Rectangle {
            y: list.currentItem?.y ?? 0; width: list.width; height: list.currentItem?.height ?? 0
            radius: 18; color: Qt.alpha(Theme.text, 0.08)
            Behavior on y { Anim {} }
            Behavior on height { Anim {} }
        }
        model: ScriptModel { values: root.found; objectProp: "id" }
        remove: Transition { Anim { property: "opacity"; to: 0; type: Anim.Effects } Anim { property: "x"; to: 60; type: Anim.Effects } }
        displaced: Transition { Anim { property: "y" } }
        move: Transition { Anim { property: "y" } }
        delegate: Item {
            id: item
            required property var modelData
            required property int index
            readonly property string sort: root.sort(modelData)
            readonly property bool here: ListView.isCurrentItem
            width: list.width
            height: sort === "image" ? 108 : modelData.lines > 1 ? 70 : 52
            Enter { of: item; order: list.fresh ? item.index : 0; dy: list.fresh ? 36 : 10; zoom: 0.96 }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onPositionChanged: root.at = item.modelData.id
                onClicked: m => m.button === Qt.MiddleButton ? Clips.forget(item.modelData.id) : root.take(item.modelData)
            }
            Rectangle {
                id: mark
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 34; radius: item.sort === "color" ? 17 : 11
                color: item.sort === "color" && /^#/.test(item.modelData.text) ? item.css(item.modelData.text) : Theme.surface
                border { width: item.sort === "color" ? 2 : 0; color: Theme.line }
                Icon { anchors.centerIn: parent; visible: item.sort !== "color" || !/^#/.test(item.modelData.text); size: 18; color: item.here ? Theme.accent : Theme.variant; text: ({ image: "image", link: "link", color: "palette", text: "notes" })[item.sort] }
            }
            // CSS writes the alpha last, Qt first
            function css(c) { const h = c.slice(1), f = h.length < 6 ? h.split("").map(x => x + x).join("") : h; return f.length === 8 ? "#" + f.slice(6) + f.slice(0, 6) : "#" + f; }
            ClippingRectangle {
                visible: item.sort === "image"
                x: 58; anchors.verticalCenter: parent.verticalCenter
                height: 92; width: Math.min(300, Math.max(60, pic.implicitHeight > 0 ? 92 * pic.implicitWidth / pic.implicitHeight : 160)); radius: 12
                color: Theme.surface
                Image { id: pic; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.height: 184; source: item.sort === "image" ? "file://" + Clips.folder + "/" + item.modelData.id : "" }
            }
            Label {
                visible: item.sort !== "image"
                anchors { left: parent.left; leftMargin: 58; right: side.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: item.modelData.text.replace(/\t/g, "  ")
                maximumLineCount: 2; elide: Text.ElideRight; wrapMode: Text.Wrap
                font.family: /[{};=<>]|^\s*(sudo|npm|git|cd) /.test(item.modelData.text) ? Config.s.termFont : Theme.textFont
            }
            Label { visible: !tools.visible; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: root.ago(item.modelData.time); color: Theme.dim; font.pixelSize: Theme.px(11) }
            Item { id: side; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } width: 74; height: 34 }
            Row {
                id: tools
                visible: item.here || item.modelData.pin
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                IconButton { icon: "keep"; size: 17; tone: item.modelData.pin ? Theme.accent : Theme.variant; onClicked: Clips.pin(item.modelData.id) }
                IconButton { visible: item.here; icon: "close"; size: 17; tone: Theme.variant; onClicked: Clips.forget(item.modelData.id) }
            }
        }
    }
    Column {
        anchors.centerIn: list
        spacing: 6
        opacity: root.found.length === 0 ? 1 : 0; scale: root.found.length === 0 ? 1 : 0.6
        Behavior on opacity { Anim { type: Anim.Effects } }
        Behavior on scale { Anim {} }
        Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "content_paste"; size: 38; color: Theme.variant }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: !Config.s.clip ? "Clipboard history is off" : Clips.items.length ? "Nothing like that" : "Copy something and it shows up here"; color: Theme.dim }
    }
    Rectangle {
        id: field
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 46; radius: 23; color: Theme.card
        Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 20; color: Theme.accent }
        Label { x: 50; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: "Search what you copied"; color: Theme.dim; font.pixelSize: Theme.px(14) }
        Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: "Enter copy   Ctrl P pin   Del remove"; color: Theme.dim; font.pixelSize: Theme.px(11) }
        TextInput {
            id: input
            x: 50; width: parent.width - 290; anchors.verticalCenter: parent.verticalCenter
            focus: true; clip: true
            color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
            font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
            onTextChanged: root.at = ""
            Keys.onPressed: ev => {
                const ctrl = ev.modifiers & Qt.ControlModifier, now = root.now;
                const turn = d => { const n = root.kinds.findIndex(k => k.value === root.kind); root.kind = root.kinds[(n + d + root.kinds.length) % root.kinds.length].value; root.at = ""; };
                if (ev.key === Qt.Key_Down) root.step(1);
                else if (ev.key === Qt.Key_Up) root.step(-1);
                else if (ev.key === Qt.Key_Tab) turn(1);
                else if (ev.key === Qt.Key_Backtab) turn(-1);
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) root.take(now);
                else if (ctrl && ev.key === Qt.Key_P && now) root.pin();
                else if (ev.key === Qt.Key_Delete && now && input.cursorPosition === input.text.length) root.drop();
                else return;
                ev.accepted = true;
            }
        }
    }
}
