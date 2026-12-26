import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.auth

// What is being installed right now, at the foot of a window: how far it is, what it asks, and every line it prints
Rectangle {
    id: root
    readonly property var j: Jobs.now
    property bool more: false
    readonly property bool there: j !== null
    readonly property bool secret: j?.ask?.kind === "secret"
    readonly property bool bad: j?.state === "failed"
    readonly property bool wide: there && (more || !!j.ask && j.log.length > 0 || bad)
    // one that shows counts, so nothing is told twice
    property bool counted: false
    readonly property bool seen: Window.window?.visible ?? false
    onSeenChanged: count(seen)
    Component.onCompleted: count(seen)
    Component.onDestruction: count(false)
    function count(on) { if (on === counted) return; counted = on; Jobs.shown += on ? 1 : -1; }
    onThereChanged: if (!there) more = false
    visible: height > 1; clip: true
    height: there ? head.height + (wide ? Math.min(240, Math.max(90, said.implicitHeight + 28)) + 12 : 0) + (answer.visible ? answer.height + 12 : 0) : 0
    Behavior on height { Anim { type: Anim.Decel } }
    radius: 24; color: bad ? Qt.tint(Theme.card, Qt.alpha(Theme.critical, 0.14)) : Theme.card

    Item {
        id: head
        width: parent.width; height: 68
        Item {
            x: 18; width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter
            Cookie { anchors.fill: parent; visible: !root.j?.end; color: Theme.accent; RotationAnimation on rotation { running: root.there && !root.j?.end && !root.j?.ask && !Config.calm; from: 0; to: 360; duration: 2600; loops: Animation.Infinite } }
            Icon { anchors.centerIn: parent; size: root.j?.end ? 28 : 17; filled: true; color: !root.j?.end ? Theme.accentText : root.bad ? Theme.critical : Theme.accent
                text: !root.j ? "" : root.j.ask ? "question_mark" : root.j.state === "done" ? "check_circle" : root.bad ? "error" : root.j.state === "stopped" ? "do_not_disturb_on" : root.j === Jobs.asking ? "lock" : "download" }
        }
        Column {
            anchors { left: parent.left; leftMargin: 66; right: acts.left; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 3
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(14); text: (root.j?.title ?? "") + (Jobs.open.length > 1 ? `  \u00b7  ${Jobs.open.length - 1} more after this` : "") }
            Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: root.j?.ask ? "Needs an answer from you" : root.j?.doing ?? "" }
        }
        Row {
            id: acts
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 8
            Label { visible: (root.j?.part ?? -1) >= 0; anchors.verticalCenter: parent.verticalCenter; color: Theme.variant; text: Math.round((root.j?.part ?? 0) * 100) + "%" }
            Btn { visible: !root.bad && !root.j?.ask; icon: root.more ? "expand_more" : "subject"; word: root.more ? "Less" : "Details"; onClicked: root.more = !root.more }
            Btn { visible: root.there && !root.j.end && (!root.j.sure || !!root.j.ask); icon: "stop_circle"; word: "Stop"; onClicked: Jobs.stop(root.j) }
            Btn { visible: root.bad && !!Jobs.fixes[root.j.fix]; main: true; icon: "build"; word: Jobs.fixes[root.j?.fix] ?? ""; onClicked: { root.more = false; Jobs.fix(root.j); } }
            Btn { visible: root.bad && !!root.j.job; icon: "refresh"; word: "Try again"; onClicked: { root.more = false; Jobs.again(root.j); } }
            Btn { visible: !!root.j?.end; icon: "close"; word: "Close"; onClicked: { root.more = false; Jobs.clear(root.j); } }
        }
        Rectangle {
            visible: (root.j?.part ?? -1) >= 0
            x: 18; width: parent.width - 36; height: 4; radius: 2; y: parent.height - 6; color: Theme.surface
            Rectangle { height: 4; radius: 2; color: Theme.accent; width: parent.width * Math.max(0, Math.min(1, root.j?.part ?? 0)); Behavior on width { Anim { type: Anim.Decel } } }
        }
    }
    Rectangle {
        id: paper
        visible: root.wide
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: answer.visible ? answer.top : parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 12 }
        radius: 16; color: Theme.surface; clip: true
        Flickable {
            id: roll
            property bool stick: true
            anchors { fill: parent; margins: 14 }
            contentHeight: said.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            onMovementEnded: stick = atYEnd
            onContentHeightChanged: if (stick) contentY = Math.max(0, contentHeight - height)
            onHeightChanged: if (stick) contentY = Math.max(0, contentHeight - height)
            TextEdit { id: said; width: roll.width; readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Theme.variant; selectionColor: Theme.accent; selectedTextColor: Theme.accentText; text: root.wide ? (root.j?.log ?? []).join("\n") : ""; font { family: "Iosevka Nerd Font"; pixelSize: Theme.px(12) } }
        }
    }
    Item {
        id: answer
        visible: !!root.j?.ask
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 20; rightMargin: 16; bottomMargin: 14 }
        height: Math.max(38, q.implicitHeight)
        readonly property bool yes: root.j?.ask?.kind === "yes"
        Label { id: q; anchors { left: parent.left; right: reply.left; rightMargin: 14; verticalCenter: parent.verticalCenter } wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; bold: true; text: root.secret ? "It wants a password typed in here. That is not possible, for your safety. Stop it, and run it in a terminal" : root.j?.ask?.text ?? "" }
        Row {
            id: reply
            anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
            Btn { visible: answer.yes; implicitHeight: 38; radius: 19; main: !(root.j?.ask?.yes ?? true); word: "No"; onClicked: Jobs.answer(root.j, "n") }
            Btn { visible: answer.yes; implicitHeight: 38; radius: 19; main: root.j?.ask?.yes ?? false; icon: "check"; word: "Yes"; onClicked: Jobs.answer(root.j, "y") }
            Field { id: words; visible: root.j?.ask?.kind === "text"; implicitHeight: 38; radius: 19; width: 180; hint: "Empty for the usual"; onSent: send.clicked() }
            Btn { id: send; visible: words.visible; implicitHeight: 38; radius: 19; main: true; icon: "send"; word: "Answer"; onClicked: { Jobs.answer(root.j, words.text); words.text = ""; } }
        }
    }
}
