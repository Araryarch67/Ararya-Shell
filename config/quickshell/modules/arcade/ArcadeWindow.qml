import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings

// Ararya Arcade: focus rounds, stages (sets of windows) and the high score
AppWindow {
    id: win
    title: "Ararya Arcade"
    page: Shell.arcadePage
    onPageChanged: Shell.arcadePage = page
    onQuit: Shell.arcade = false
    Component.onCompleted: Stages.refresh()
    pages: [
        { name: "Focus", icon: "timer", body: focusing },
        { name: "Stages", icon: "view_quilt", body: stages },
        { name: "High score", icon: "trophy", body: scores }]
    mood: page === 1 ? (Stages.busy ? "work" : Stages.error ? "worry" : "idle") : page === 2 ? "happy" : Focus.paused ? "sleep" : Focus.on ? "work" : Focus.phase === "rest" ? "happy" : "idle"
    says: page === 1 ? (Stages.doing === "open" ? "Setting the stage" : Stages.error || (Stages.list.length ? "Pick a stage and I put everything in its place. I close nothing." : "Set up your windows the way you like, then save them as a stage."))
        : page === 2 ? (Score.won.length === Score.badges.length ? "You cleared the whole arcade. I have nothing left to teach you." : `${Score.badges.length - Score.won.length} badges are still behind the counter.`)
        : Focus.paused ? "Paused. The machine keeps your place." : Focus.on ? "I hold the door. Nobody gets in unless it is urgent." : Focus.phase === "rest" ? "Good round! Stand up, look outside." : "Insert coin. I keep the notifications quiet while you play."

    Component {
        id: focusing
        Item {
            id: f
            property int pick: Score.keep.minutes
            Item {
                id: dial
                width: 300; height: 300; x: (parent.width - width) / 2; y: 6
                Ring { anchors.fill: parent; stroke: 12; wavy: Focus.on; moving: Focus.quiet; value: Focus.phase ? 1 - Focus.left / Focus.total : 0; tone: Focus.phase === "rest" ? Theme.variant : Theme.accent; Behavior on value { Anim { type: Anim.Decel; duration: 600 } } }
                Column {
                    anchors.centerIn: parent; spacing: 2
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: Focus.phase ? Focus.clock : `${String(f.pick).padStart(2, "0")}:00`; bold: true; font.pixelSize: Theme.px(58) }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.dim; text: Focus.paused ? "Paused" : Focus.on ? "Focus" : Focus.phase === "rest" ? "Break" : "Ready" }
                }
            }
            Item {
                anchors { top: dial.bottom; topMargin: 22; horizontalCenter: parent.horizontalCenter } width: parent.width; height: 48
                Row {
                    visible: !Focus.phase; anchors.centerIn: parent; spacing: 16
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        IconButton { implicitWidth: 40; implicitHeight: 40; icon: "remove"; size: 20; enabled: f.pick > 5; onClicked: f.pick = Math.max(5, f.pick - 5) }
                        IconButton { implicitWidth: 40; implicitHeight: 40; icon: "add"; size: 20; enabled: f.pick < 180; onClicked: f.pick = Math.min(180, f.pick + 5) }
                    }
                    Chips { anchors.verticalCenter: parent.verticalCenter; width: 300; options: [15, 25, 45, 60].map(n => ({ name: n + " min", value: n })); value: f.pick; onPicked: v => f.pick = v }
                    Btn { anchors.verticalCenter: parent.verticalCenter; implicitHeight: 46; radius: 23; main: true; icon: "play_arrow"; word: "Start"; onClicked: Focus.start(f.pick) }
                }
                Row {
                    visible: Focus.phase !== ""; anchors.centerIn: parent; spacing: 10
                    Btn { implicitHeight: 46; radius: 23; main: true; icon: Focus.paused ? "play_arrow" : "pause"; word: Focus.paused ? "Continue" : "Pause"; onClicked: Focus.pause() }
                    Btn { implicitHeight: 46; radius: 23; icon: "more_time"; word: "5 minutes more"; onClicked: Focus.more(5) }
                    Btn { implicitHeight: 46; radius: 23; icon: "stop"; word: Focus.on ? "Give up" : "Skip the break"; onClicked: Focus.stop() }
                }
            }
            Row {
                visible: Focus.missed.length === 0
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } spacing: 12
                Repeater {
                    model: [{ n: Score.keep.lastDay === Score.today() ? Score.keep.dayRounds : 0, w: "rounds today" }, { n: Score.keep.lastDay === Score.today() ? Score.keep.dayFocus : 0, w: "minutes today" }, { n: Score.streak, w: "days in a row" }]
                    Rectangle {
                        id: fact
                        required property var modelData
                        required property int index
                        width: 190; height: 96; radius: 26; color: Theme.card
                        Enter { of: fact; order: 3 + fact.index; dy: 40 }
                        Column { anchors.centerIn: parent; spacing: 2
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: fact.modelData.n; bold: true; font.pixelSize: Theme.px(30); color: Theme.accent }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: fact.modelData.w; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                    }
                }
            }
            Rectangle {
                visible: Focus.missed.length > 0
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 132; radius: 26; color: Theme.card
                Label { x: 20; y: 14; text: "Waited outside"; bold: true; color: Theme.accent }
                Btn { anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 8 } word: "Clear"; onClicked: Focus.missed = [] }
                ListView {
                    id: waited
                    x: 20; y: 46; width: parent.width - 40; height: parent.height - 56; clip: true; model: Focus.missed
                    delegate: Item {
                        required property var modelData
                        width: waited.width; height: 26
                        Label { width: 130; elide: Text.ElideRight; text: modelData.app; color: Theme.dim; font.pixelSize: Theme.px(12) }
                        Label { x: 140; width: parent.width - 200; elide: Text.ElideRight; text: modelData.title; font.pixelSize: Theme.px(13) }
                        Label { anchors.right: parent.right; text: Sys.time(modelData.time); color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                }
            }
        }
    }

    Component {
        id: stages
        Item {
            Rectangle {
                id: maker
                width: parent.width; height: 74; radius: 24; color: Theme.card
                function save() { const n = name.text.trim(); if (n) { Stages.run("save", n); name.text = ""; } }
                Column {
                    x: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Label { text: "Save what is open now"; font.pixelSize: Theme.px(14) }
                    Label { text: "Apps, workspaces and terminal folders"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
                Row {
                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 10
                    Field { id: name; width: 220; hint: "Name, like Riflay"; Keys.onReturnPressed: maker.save() }
                    Btn { main: true; icon: "add"; word: Stages.list.some(s => s.name === name.text.trim()) ? "Replace" : "Save"; opacity: name.text.trim() && !Stages.busy ? 1 : 0.5; onClicked: maker.save() }
                }
            }
            ListView {
                id: sets
                anchors { top: maker.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 10; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: Stages.list; objectProp: "name" }
                displaced: Transition { Anim { property: "y" } }
                delegate: Rectangle {
                    id: set
                    required property var modelData
                    required property int index
                    property bool sure: false
                    Timer { running: set.sure; interval: 4000; onTriggered: set.sure = false }
                    width: sets.width; height: apps.height + 74; radius: 24; color: Theme.card
                    Enter { of: set; order: set.index; dy: 34; fade: false }
                    Label { x: 22; y: 20; width: parent.width - 260; elide: Text.ElideRight; text: set.modelData.name; bold: true; font.pixelSize: Theme.px(17) }
                    Row {
                        anchors { right: parent.right; rightMargin: 16; top: parent.top; topMargin: 14 } spacing: 8
                        IconButton { visible: !set.sure; implicitWidth: 34; implicitHeight: 34; icon: "delete"; size: 18; enabled: !Stages.busy; onClicked: set.sure = true }
                        Btn { visible: set.sure; danger: true; icon: "delete"; word: "Delete it?"; onClicked: Stages.run("delete", set.modelData.name) }
                        Btn { main: true; icon: "play_arrow"; word: "Open"; opacity: Stages.busy ? 0.5 : 1; onClicked: Stages.run("open", set.modelData.name) }
                    }
                    Flow {
                        id: apps
                        x: 22; y: 58; width: parent.width - 44; spacing: 8
                        Repeater {
                            model: set.modelData.apps
                            Rectangle {
                                id: chip
                                required property var modelData
                                width: Math.min(apps.width, line.implicitWidth + 24); height: 34; radius: 17; color: Theme.surface
                                Row {
                                    id: line
                                    x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    Rectangle { width: 22; height: 22; radius: 11; color: Theme.selected; Label { anchors.centerIn: parent; text: chip.modelData.ws; bold: true; color: Theme.selectedText; font.pixelSize: Theme.px(11) } }
                                    Image { anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; sourceSize: Qt.size(36, 36); source: chip.modelData.icon.startsWith("/") ? "file://" + chip.modelData.icon : Quickshell.iconPath(chip.modelData.icon || chip.modelData.class, "application-x-executable") }
                                    Label { anchors.verticalCenter: parent.verticalCenter; text: chip.modelData.name; font.pixelSize: Theme.px(13) }
                                    Label { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: chip.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                                }
                            }
                        }
                    }
                }
            }
            Rara { anchors { centerIn: sets } visible: Stages.list.length === 0; size: 100; mood: "idle" }
        }
    }

    Component {
        id: scores
        Item {
            Rectangle {
                id: board
                width: parent.width; height: 104; radius: 26; color: Theme.card
                Column {
                    x: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 0
                    Label { text: "High score"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Label {
                        id: total
                        property real n: 0
                        text: String(Math.round(n)).padStart(6, "0"); bold: true; color: Theme.accent; font { family: Theme.numberFont ?? Theme.textFont; pixelSize: Theme.px(44); letterSpacing: 4 }
                        NumberAnimation on n { to: Score.points; duration: 1100 * Config.speed; easing.type: Easing.OutQuint }
                    }
                }
                Label { anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter } horizontalAlignment: Text.AlignRight; lineHeight: 1.3; color: Theme.dim; text: `${Score.won.length} of ${Score.badges.length} badges\n${Score.stat("focus")} minutes of focus`; font.pixelSize: Theme.px(13) }
            }
            GridView {
                id: grid
                anchors { top: board.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right; rightMargin: -10 }
                clip: true; cellWidth: width / 2; cellHeight: 86; boundsBehavior: Flickable.StopAtBounds
                model: Score.badges
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool got: !!Score.keep.won[modelData.id]
                    readonly property real part: Math.min(1, Score.stat(modelData.stat) / modelData.goal)
                    width: grid.cellWidth; height: grid.cellHeight
                    Rectangle {
                        id: badge
                        width: parent.width - 10; height: 76; radius: 22; color: cell.got ? Theme.selected : Theme.card
                        Enter { of: badge; order: cell.index; dy: 30; fade: false }
                        Item {
                            x: 14; width: 48; height: 48; anchors.verticalCenter: parent.verticalCenter
                            Rectangle { visible: cell.got; anchors.fill: parent; radius: 24; color: Theme.accent }
                            Ring { visible: !cell.got; anchors.fill: parent; stroke: 3; value: cell.part }
                            Icon { anchors.centerIn: parent; text: cell.modelData.icon; size: 22; filled: cell.got; color: cell.got ? Theme.accentText : Theme.dim }
                        }
                        Column {
                            x: 76; width: parent.width - 140; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Label { width: parent.width; elide: Text.ElideRight; text: cell.modelData.name; bold: cell.got; font.pixelSize: Theme.px(14); color: cell.got ? Theme.selectedText : Theme.text }
                            Label { width: parent.width; elide: Text.ElideRight; text: cell.modelData.note; font.pixelSize: Theme.px(12); color: cell.got ? Theme.selectedText : Theme.dim }
                        }
                        Label { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: cell.modelData.points; font.pixelSize: Theme.px(13); bold: true; color: cell.got ? Theme.selectedText : Theme.dim }
                    }
                }
            }
        }
    }
}
