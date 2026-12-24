import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Click a shortcut, then press the new keys
Column {
    id: root
    spacing: 18
    property string editing: ""      // first id of the row being changed
    property string problem: ""
    property string at: ""           // row the problem belongs to
    property bool sure: false
    readonly property string query: find.text.trim().toLowerCase()
    function begin(e) { editing = e.ids[0]; problem = ""; at = e.ids[0]; catcher.forceActiveFocus(); }
    function end() { editing = ""; }
    Component.onCompleted: Binds.refresh()

    // while waiting for keys Hyprland must not act on them
    ShortcutInhibitor { window: root.QsWindow.window; enabled: root.editing !== "" }

    Item {
        id: catcher
        width: 0; height: 0
        onActiveFocusChanged: if (!activeFocus) root.end()
        function name(ev) {
            const k = ev.key;
            if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k);
            if (k >= Qt.Key_F1 && k <= Qt.Key_F24) return "F" + (k - Qt.Key_F1 + 1);
            // by position, because Shift turns 1 into !
            const code = ({ 10: "1", 11: "2", 12: "3", 13: "4", 14: "5", 15: "6", 16: "7", 17: "8", 18: "9", 19: "0", 20: "minus", 21: "equal", 34: "bracketleft", 35: "bracketright", 47: "semicolon", 48: "apostrophe", 49: "grave", 51: "backslash", 59: "comma", 60: "period", 61: "slash" })[ev.nativeScanCode];
            if (code) return code;
            return ({ [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "KP_Enter", [Qt.Key_Space]: "space",
                [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab", [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
                [Qt.Key_Print]: "Print", [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume", [Qt.Key_VolumeDown]: "XF86AudioLowerVolume", [Qt.Key_VolumeMute]: "XF86AudioMute", [Qt.Key_MicMute]: "XF86AudioMicMute",
                [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp", [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown", [Qt.Key_MediaNext]: "XF86AudioNext", [Qt.Key_MediaPrevious]: "XF86AudioPrev", [Qt.Key_MediaPlay]: "XF86AudioPlay", [Qt.Key_MediaTogglePlayPause]: "XF86AudioPlay" })[k] ?? "";
        }
        Keys.onPressed: ev => {
            if (root.editing === "") return;
            ev.accepted = true;
            if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R].includes(ev.key)) return;
            const e = Binds.entries.find(x => x.ids[0] === root.editing);
            const mods = [[Qt.MetaModifier, "SUPER"], [Qt.ControlModifier, "CTRL"], [Qt.AltModifier, "ALT"], [Qt.ShiftModifier, "SHIFT"]].filter(m => ev.modifiers & m[0]).map(m => m[1]);
            if (!e || (ev.key === Qt.Key_Escape && mods.length === 0)) { root.end(); return; }
            if (ev.key === Qt.Key_Backspace && mods.length === 0) { Binds.disable(e); root.end(); return; }
            const key = name(ev);
            if (key === "") root.problem = "That key cannot be used";
            else if (e.digits && !/^\d$/.test(key)) root.problem = "Hold the new modifier keys and press any number";
            else if (!mods.some(m => m !== "SHIFT") && !/^(F\d+|Print|XF86.*)$/.test(key)) root.problem = "Add Super, Ctrl, or Alt";
            else {
                root.problem = Binds.set(e, mods, key);
                if (root.problem === "") root.end();
            }
        }
    }

    Rectangle {
        width: root.width; height: 42; radius: 21
        color: Theme.card
        Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 18; color: Theme.dim }
        Label { x: 46; anchors.verticalCenter: parent.verticalCenter; visible: find.text === ""; text: "Search shortcuts"; color: Theme.dim }
        TextInput {
            readonly property bool navStop: true
            id: find
            x: 46; width: parent.width - 64
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
            font { family: Theme.textFont; pixelSize: Theme.px(13); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
        }
    }
    Label { leftPadding: 18; text: "Click a shortcut, then press the new keys. Backspace turns it off, Esc cancels."; color: Theme.dim; font.pixelSize: Theme.px(12) }

    Repeater {
        model: Binds.groups
        Group {
            id: group
            required property var modelData
            readonly property var found: modelData.rows.filter(e => root.query === "" || (e.desc + " " + Binds.pretty(e.now).join(" ")).toLowerCase().includes(root.query))
            title: modelData.name
            visible: found.length > 0
            Repeater {
                model: group.found
                SetRow {
                    id: row
                    required property var modelData
                    readonly property bool active: root.editing === modelData.ids[0]
                    title: modelData.desc
                    note: root.at === modelData.ids[0] ? root.problem : ""
                    IconButton {
                        visible: row.modelData.changed && !row.active
                        icon: "undo"; size: 17; tone: Theme.variant
                        onClicked: { root.at = row.modelData.ids[0]; root.problem = Binds.reset(row.modelData); }
                    }
                    Rectangle {
                        width: caps.width + 20; height: 38; radius: 19
                        color: row.active ? Theme.selected : Theme.surface
                        Behavior on color { CAnim {} }
                        Row {
                            id: caps
                            anchors.centerIn: parent
                            spacing: 4
                            Label { visible: row.active || row.modelData.off; height: 24; verticalAlignment: Text.AlignVCenter; leftPadding: 6; rightPadding: 6; text: row.active ? "Press new keys" : "Off"; color: row.active ? Theme.selectedText : Theme.dim }
                            Repeater {
                                model: row.active || row.modelData.off ? [] : Binds.pretty(row.modelData.now, row.modelData.digits)
                                Rectangle {
                                    id: cap
                                    required property string modelData
                                    width: Math.max(24, k.implicitWidth + 14); height: 24; radius: 7
                                    color: row.modelData.changed ? Theme.accent : Theme.line
                                    Label { id: k; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.px(12); color: row.modelData.changed ? Theme.accentText : Theme.text }
                                }
                            }
                        }
                        StateLayer { onClicked: row.active ? root.end() : root.begin(row.modelData) }
                    }
                }
            }
        }
    }
    Group {
        SetRow {
            title: "Reset all shortcuts"; note: "Back to the keys in hyprland.lua"
            Rectangle {
                width: word.implicitWidth + 32; height: 34; radius: 17
                color: root.sure ? Theme.critical : Theme.surface
                Label { id: word; anchors.centerIn: parent; text: root.sure ? "Sure?" : "Reset"; color: root.sure ? Theme.base : Theme.text }
                StateLayer { onClicked: { if (root.sure) Binds.resetAll(); root.sure = !root.sure; } }
                Timer { running: root.sure; interval: 4000; onTriggered: root.sure = false }
            }
        }
    }
}
