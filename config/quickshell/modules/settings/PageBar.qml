import QtQuick
import qs.config

Column {
    spacing: 18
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
