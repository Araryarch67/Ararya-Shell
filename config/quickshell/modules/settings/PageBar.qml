import QtQuick
import qs.config
import qs.components

Column {
    id: root
    spacing: 18
    // the same bar, made for each side of the screen
    Label { text: "Bar theme"; bold: true; color: Theme.accent }
    Row {
        id: themes
        width: parent.width; spacing: 12
        Repeater {
            model: [{ id: "left", name: "Left" }, { id: "bottom", name: "Bottom" }, { id: "right", name: "Right" }, { id: "top", name: "Top" }]
            Rectangle {
                id: pick
                required property var modelData
                readonly property bool on: Theme.bar === modelData.id
                readonly property bool flat: modelData.id === "top" || modelData.id === "bottom"
                width: (themes.width - 36) / 4; height: shot.height + 54; radius: 24; color: on ? Theme.selected : Theme.card
                Behavior on color { CAnim {} }
                Rectangle {
                    id: shot
                    x: 12; y: 12; width: parent.width - 24; height: Math.round(width * 0.62); radius: 12; color: Theme.surface; clip: true
                    Rectangle {
                        id: bar
                        readonly property int thick: 13
                        x: pick.modelData.id === "right" ? parent.width - width - 4 : 4; y: pick.modelData.id === "bottom" ? parent.height - height - 4 : 4
                        width: pick.flat ? parent.width - 8 : thick; height: pick.flat ? thick : parent.height - 8; radius: 5; color: Theme.base
                        // what is in it: workspaces, title, clock and status
                        Repeater {
                            model: [[0.05, 0.3, true], [0.42, 0.16, false], [0.68, 0.27, true]]
                            Rectangle {
                                required property var modelData
                                readonly property real run: pick.flat ? bar.width : bar.height
                                x: pick.flat ? run * modelData[0] : 4; y: pick.flat ? 4 : run * modelData[0]
                                width: pick.flat ? run * modelData[1] : 5; height: pick.flat ? 5 : run * modelData[1]; radius: 2.5
                                color: pick.on ? Theme.accent : modelData[2] ? Theme.variant : Theme.dim
                                Behavior on color { CAnim {} }
                            }
                        }
                    }
                }
                Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 13 } text: pick.modelData.name; bold: pick.on; color: pick.on ? Theme.selectedText : Theme.text }
                StateLayer { navFirst: pick.on; onClicked: Config.s.bar = pick.modelData.id }
            }
        }
    }
    Group {
        title: "Workspace"
        SetChoice { title: "Style"; key: "pacman"; options: [{ name: "Pac-Man", value: true }, { name: "Numbers", value: false }] }
        SetChoice { title: "Workspaces per page"; key: "workspaces"; options: [3, 5, 7, 10].map(n => ({ name: String(n), value: n })) }
    }
    Group {
        title: "Bar items"
        SetToggle { title: "Window title"; note: "Name of the active window in the middle of the bar"; key: "showTitle" }
        SetToggle { title: "Tray"; note: "Icons of apps running in the background"; key: "showTray" }
        SetToggle { title: "Calendar icon"; note: "Above the clock"; key: "clockIcon" }
        SetChoice { title: "Clock"; key: "clock12"; options: [{ name: "14:05", value: false }, { name: "2:05 PM", value: true }] }
    }
}
