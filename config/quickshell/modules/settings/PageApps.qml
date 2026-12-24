import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The app that opens each kind of file or link
Column {
    id: root
    property string open: ""
    spacing: 18
    Component.onCompleted: DefaultApps.refresh()
    Label { visible: text !== ""; leftPadding: 18; width: root.width; wrapMode: Text.WordWrap; text: DefaultApps.error; color: Theme.critical }
    Repeater {
        model: [
            { title: "Everyday", roles: ["browser", "terminal", "files", "editor", "mail"] },
            { title: "Files", roles: ["image", "video", "music", "pdf", "archive"] }
        ]
        Group {
            id: group
            required property var modelData
            title: modelData.title
            Repeater {
                model: group.modelData.roles
                Item {
                    id: role
                    required property string modelData
                    readonly property var r: DefaultApps.roles.find(x => x.role === modelData) ?? ({ name: "", icon: "", now: "", apps: [] })
                    readonly property var now: r.apps.find(a => a.id === r.now) ?? null
                    readonly property bool wide: root.open === modelData && r.apps.length > 0
                    width: parent.width
                    height: 58 + (wide ? list.implicitHeight + 8 : 0)
                    clip: true
                    Behavior on height { Anim { type: Anim.Decel; duration: 320 * Config.s.speed } }
                    Rectangle {
                        x: 6; width: parent.width - 12; height: 58; radius: 14; color: "transparent"
                        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: role.r.icon; size: 21; color: Theme.variant }
                        Label { x: 50; anchors.verticalCenter: parent.verticalCenter; text: role.r.name; font.pixelSize: Theme.px(14) }
                        Row {
                            anchors { right: arrow.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            IconImage { visible: !!role.now; anchors.verticalCenter: parent.verticalCenter; implicitSize: 22; source: Quickshell.iconPath(role.now?.icon ?? "", "application-x-executable") }
                            Label { anchors.verticalCenter: parent.verticalCenter; text: role.now?.name ?? (role.r.apps.length > 0 ? "Not set" : "No app installed"); color: role.now ? Theme.text : Theme.dim }
                        }
                        Icon {
                            id: arrow
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            text: "expand_more"; size: 19; color: Theme.dim
                            opacity: role.r.apps.length > 0 ? 1 : 0
                            rotation: role.wide ? 180 : 0
                            Behavior on rotation { Anim { type: Anim.FastSpatial } }
                        }
                        StateLayer { enabled: role.r.apps.length > 0; onClicked: root.open = role.wide ? "" : role.modelData }
                    }
                    Column {
                        id: list
                        y: 58; x: 14; width: parent.width - 28
                        opacity: role.wide ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { Anim { type: Anim.Effects } }
                        spacing: 2
                        Repeater {
                            model: role.r.apps
                            Rectangle {
                                id: app
                                required property var modelData
                                required property int index
                                readonly property bool on: modelData.id === role.r.now
                                Enter { of: app; order: app.index; dy: -14; zoom: 0.97; when: role.wide }
                                width: list.width; height: 44; radius: 14
                                color: on ? Theme.selected : "transparent"
                                Behavior on color { CAnim {} }
                                IconImage { x: 12; anchors.verticalCenter: parent.verticalCenter; implicitSize: 24; source: Quickshell.iconPath(app.modelData.icon, "application-x-executable") }
                                Label { x: 48; anchors.verticalCenter: parent.verticalCenter; text: app.modelData.name; bold: app.on; color: app.on ? Theme.selectedText : Theme.text }
                                Icon { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "check"; size: 19; color: Theme.selectedText; scale: app.on ? 1 : 0; Behavior on scale { Anim { type: Anim.FastSpatial } } }
                                StateLayer { onClicked: if (!app.on) DefaultApps.set(role.modelData, app.modelData.id) }
                            }
                        }
                    }
                }
            }
        }
    }
    Label { leftPadding: 18; width: root.width; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Browser, terminal and file manager are also used by SUPER + B, SUPER + Enter and SUPER + E. A new app shows up here once it is installed." }
}
