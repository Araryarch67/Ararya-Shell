import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Asks for the password when an app needs administrator rights (polkit agent).
// hyprpolkitagent stays as the reserve: it steps aside while the shell runs and
// is started again the moment the shell is gone, for whatever reason.
Scope {
    id: root
    property var fake: null
    readonly property var flow: fake ?? agent?.flow ?? null
    readonly property bool active: !!flow && (fake ? true : agent?.isActive ?? false)     // the flow arrives after isActive

    Process {
        running: true
        stdinEnabled: true
        command: ["setsid", "sh", "-c", "trap '' TERM HUP INT; systemctl --user stop hyprpolkitagent; for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -u \"$(id -u)\" -x hyprpolkitagent >/dev/null || break; sleep 0.3; done; sleep 0.4; echo free; cat >/dev/null; sleep 2; pgrep -u \"$(id -u)\" -x 'qs|quickshell|[.]quickshell-wra' >/dev/null || systemctl --user start hyprpolkitagent"]
        stdout: SplitParser { onRead: if (!root.agent) { root.agent = maker.createObject(root); ask.start(); } }
    }
    // One try only, and what was refused stays: Quickshell crashes when a refused agent is destroyed
    property var agent: null
    Component { id: maker; PolkitAgent {} }
    Timer {
        id: ask
        interval: 4000
        onTriggered: {
            if (root.agent.isRegistered) return;
            console.warn("could not become the polkit agent, leaving it to hyprpolkitagent");
            Quickshell.execDetached(["systemctl", "--user", "start", "hyprpolkitagent"]);
        }
    }

    property bool open: false
    property bool alive: false        // stays a moment longer, for the way out
    onOpenChanged: if (open) { gone.stop(); alive = true; } else gone.start()
    Timer { id: gone; interval: 260 * Config.speed; onTriggered: root.alive = false }
    property bool wrong: false
    property bool passed: false
    property bool busy: false
    property string message: ""
    property string action: ""
    property string who: ""
    onActiveChanged: {
        if (active) { message = flow.message + (Jobs.asking && /python3/.test(flow.message) ? `\n\nFor: ${Jobs.asking.title}` : ""); action = flow.actionId; who = flow.selectedIdentity?.displayName || flow.selectedIdentity?.name || Quickshell.env("USER"); passed = false; wrong = false; busy = false; open = true; }
        else { busy = false; if (passed) bye.start(); else open = false; }
    }
    Timer { id: bye; interval: 420 * Config.speed; onTriggered: root.open = false }
    Connections {
        target: root.flow
        function onAuthenticationSucceeded() { root.passed = true; root.busy = false; }
        function onAuthenticationFailed() { root.busy = false; root.wrong = true; }
        function onSelectedIdentityChanged() { root.who = root.flow?.selectedIdentity?.displayName || root.flow?.selectedIdentity?.name || root.who; }
    }

    LazyLoader {
        active: root.alive
        PanelWindow {
            id: win
            readonly property real p: stage.p
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "ararya-auth"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            function send() {
                if (!input.text || root.busy || !root.flow?.isResponseRequired) return;
                const word = input.text;
                input.text = ""; root.wrong = false; root.busy = true;
                root.flow.submit(word);
            }
            function stop() { if (root.flow && !root.passed) root.flow.cancelAuthenticationRequest(); root.open = false; }

            Item {
                id: stage
                anchors.fill: parent
                property bool made: false
                property real p: made && root.open ? 1 : 0
                Behavior on p { Anim { type: root.open ? Anim.Spatial : Anim.Accel; duration: (root.open ? 620 : 240) * Config.speed } }
                Component.onCompleted: made = true
                Keys.onPressed: ev => nav.press(ev)
                Keys.onReleased: ev => nav.release(ev)
                Keys.onEscapePressed: win.stop()
                Navigator { id: nav }
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.55 * Math.min(1, stage.p) }
                MouseArea { anchors.fill: parent; hoverEnabled: true }

                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: 420; height: body.implicitHeight + 56
                    // grows out of a small round shape
                    radius: 32 + (1 - Math.min(1, stage.p)) * 80
                    color: Theme.base
                    border { width: 1; color: Theme.line }
                    opacity: Math.min(1, stage.p * 1.6)
                    transform: [Scale { origin.x: card.width / 2; origin.y: card.height / 2; xScale: 0.55 + 0.45 * stage.p; yScale: 0.4 + 0.6 * stage.p }, Translate { id: shake }, Translate { y: 90 * (1 - stage.p) }]
                    Behavior on height { Anim {} }
                    SequentialAnimation {
                        id: no
                        readonly property int t: 65
                        NumberAnimation { target: shake; property: "x"; to: -16; duration: no.t; easing.type: Easing.OutQuad }
                        NumberAnimation { target: shake; property: "x"; to: 13; duration: no.t; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: shake; property: "x"; to: -8; duration: no.t; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: shake; property: "x"; to: 5; duration: no.t; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: shake; property: "x"; to: 0; duration: no.t; easing.type: Easing.OutQuad }
                    }
                    Connections { target: root; function onWrongChanged() { if (root.wrong && !Config.calm) no.restart(); } }

                    Column {
                        id: body
                        x: 28; y: 28; width: parent.width - 56; spacing: 16
                        Item {
                            id: badge
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 84; height: 84
                            Enter { of: badge; order: 2; dy: 0; zoom: 0.2 }
                            Cookie {
                                id: cookie
                                anchors.fill: parent
                                color: root.wrong ? Theme.critical : root.passed ? Theme.accent : Theme.selected
                                Behavior on color { CAnim {} }
                                // round when done, deeper petals while the password is checked
                                depth: root.passed ? 0 : root.busy ? 0.32 : 0.2
                                Behavior on depth { Anim {} }
                                NumberAnimation on rotation { from: 0; to: 360; duration: root.busy ? 2600 : 16000; loops: Animation.Infinite; running: root.open && !Config.calm }
                            }
                            Icon {
                                id: sign
                                anchors.centerIn: parent; size: 34; filled: true
                                text: root.passed ? "lock_open" : root.wrong ? "lock_reset" : "lock"
                                color: root.wrong ? Theme.base : root.passed ? Theme.accentText : Theme.selectedText
                                onTextChanged: pop.restart()
                                Anim { id: pop; target: sign; property: "scale"; from: 0.4; to: 1; type: Anim.FastSpatial }
                            }
                        }
                        Label { id: head; Enter { of: head; order: 3; zoom: 1 } width: parent.width; horizontalAlignment: Text.AlignHCenter; bold: true; font.pixelSize: Theme.px(21); text: root.passed ? "Unlocked" : "Your password, please" }
                        Label { id: why; Enter { of: why; order: 4; zoom: 1 } width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 5; elide: Text.ElideRight; color: Theme.variant; text: root.message }
                        Rectangle {
                            id: chip
                            Enter { of: chip; order: 5; zoom: 0.8 }
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: person.implicitWidth + 28; height: 32; radius: 16; color: Theme.card
                            Row { id: person; anchors.centerIn: parent; spacing: 7
                                Icon { anchors.verticalCenter: parent.verticalCenter; text: "person"; size: 16; color: Theme.accent }
                                Label { anchors.verticalCenter: parent.verticalCenter; text: root.who } }
                        }
                        Rectangle {
                            id: field
                            Enter { of: field; order: 6; zoom: 0.94 }
                            width: parent.width; height: 56; radius: input.text ? 20 : 28
                            Behavior on radius { Anim { type: Anim.FastSpatial } }
                            color: Theme.card
                            border { width: 2; color: root.wrong ? Theme.critical : input.activeFocus ? Theme.accent : "transparent" }
                            Behavior on border.color { CAnim {} }
                            clip: true
                            readonly property bool open: root.flow?.responseVisible ?? false
                            Label { x: 22; anchors.verticalCenter: parent.verticalCenter; opacity: input.text ? 0 : 1; Behavior on opacity { Anim { type: Anim.Effects } } color: root.wrong ? Theme.critical : Theme.dim; text: root.busy ? "Checking" : root.wrong ? "That was not right, try again" : (root.flow?.inputPrompt ?? "Password").replace(/:\s*$/, "") || "Password" }
                            TextInput {
                                readonly property bool navStop: true
                                id: input
                                x: 22; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter
                                focus: true; clip: true
                                echoMode: field.open ? TextInput.Normal : TextInput.Password
                                opacity: field.open ? 1 : 0
                                color: Theme.text
                                font { family: Theme.textFont; pixelSize: Theme.px(15) }
                                Component.onCompleted: forceActiveFocus()
                                onTextEdited: root.wrong = false
                                onAccepted: win.send()
                                Keys.onEscapePressed: win.stop()
                            }
                            // every letter lands as its own little shape
                            Row {
                                visible: !field.open
                                x: Math.min(22, field.width - 72 - width); anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Behavior on x { Anim { type: Anim.FastSpatial } }
                                Repeater {
                                    model: input.text.length
                                    Cookie {
                                        id: dot
                                        required property int index
                                        width: 14; height: 14; color: Theme.accent
                                        bumps: [4, 5, 3, 6, 5][index % 5]; depth: [0.28, 0.25, 0.3, 0.22, 0.25][index % 5]
                                        Component.onCompleted: { grow.start(); turn.start(); }
                                        Anim { id: grow; target: dot; property: "scale"; from: 0; to: 1; type: Anim.FastSpatial }
                                        Anim { id: turn; target: dot; property: "rotation"; from: -140; to: 0; type: Anim.Decel; duration: 420 * Config.speed }
                                    }
                                }
                            }
                            Rectangle {
                                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                width: 40; height: 40; radius: input.text ? 14 : 20
                                Behavior on radius { Anim { type: Anim.FastSpatial } }
                                color: input.text ? Theme.accent : Theme.surface
                                Behavior on color { CAnim {} }
                                Icon { anchors.centerIn: parent; size: 20; text: "arrow_forward"; color: input.text ? Theme.accentText : Theme.dim }
                                StateLayer { onClicked: win.send() }
                            }
                        }
                        Item {
                            id: foot
                            Enter { of: foot; order: 7; zoom: 1 }
                            width: parent.width; height: 34
                            Label { anchors { left: parent.left; right: cancel.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideMiddle; text: root.flow?.supplementaryMessage || root.action; color: Theme.dim; font.pixelSize: Theme.px(11) }
                            Rectangle {
                                id: cancel
                                anchors.right: parent.right
                                width: word.implicitWidth + 34; height: 34; radius: 17; color: Theme.card
                                Label { id: word; anchors.centerIn: parent; text: "Cancel" }
                                StateLayer { onClicked: win.stop() }
                            }
                        }
                    }
                }
            }
        }
    }
}
