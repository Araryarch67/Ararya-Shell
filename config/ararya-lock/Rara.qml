import QtQuick
import QtQuick.Shapes

// Rara again (see components/Rara.qml in the shell). The lock screen runs on its own, so it has its own copy.
// mood: idle, happy, sleep, worry, work
Item {
    id: root
    property real size: 48
    property string mood: "idle"
    property color body: mood === "worry" ? "#ff6b6b" : "#fdfaf2"
    Behavior on body { ColorAnimation { duration: 250 } }
    readonly property color ink: "#14161a"
    property point look: Qt.point(0, 0)        // -1 to 1
    property bool alive: true
    width: size; height: size
    readonly property real u: size / 24
    property bool step: false                   // two pictures, like in the old machines
    property bool shut: false
    readonly property bool moving: alive && visible && Window.visibility !== Window.Hidden
    Timer { running: root.moving && root.mood !== "sleep"; repeat: true; interval: root.mood === "work" || root.mood === "happy" ? 150 : 320; onTriggered: root.step = !root.step }
    Timer { running: root.moving && root.mood !== "sleep"; repeat: true; interval: 2600; onTriggered: { root.shut = true; open.start(); interval = 1800 + Math.random() * 3600; } }
    Timer { id: open; interval: 130; onTriggered: root.shut = false }

    Rectangle {      // shadow
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -root.u * 2.2 }
        width: root.size * (0.62 - me.lift * 0.06); height: root.u * 1.6; radius: height / 2
        color: "black"; opacity: 0.22
    }
    Item {
        id: me
        property real lift: 0
        width: parent.width; height: parent.height
        y: -lift * root.u * 1.4
        SequentialAnimation on lift {
            running: root.moving
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: root.mood === "happy" ? 260 : root.mood === "sleep" ? 1900 : 1000; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: root.mood === "happy" ? 260 : root.mood === "sleep" ? 1900 : 1000; easing.type: Easing.InOutSine }
        }
        Shape {
            width: 24; height: 24
            scale: root.u; transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1; fillColor: root.body
                PathSvg { path: root.step ? "M2 22.5 V11.5 A10 10 0 0 1 22 11.5 V22.5 L18.7 19.6 L15.3 22.5 L12 19.6 L8.7 22.5 L5.3 19.6 Z" : "M2 20.4 V11.5 A10 10 0 0 1 22 11.5 V20.4 L20.3 22.5 L17 19.6 L13.7 22.5 L10.3 22.5 L7 19.6 L3.7 22.5 Z" }
            }
        }
        Repeater {
            model: [7.9, 16.1]
            Item {
                id: eye
                required property real modelData
                readonly property bool closed: root.shut || root.mood === "sleep"
                x: modelData * root.u; y: 10.6 * root.u
                // white, pupil; a line when closed, an arc when happy
                Rectangle {
                    visible: root.mood !== "happy"
                    anchors.centerIn: parent
                    width: 5.2 * root.u; height: eye.closed ? 1.1 * root.u : 6.4 * root.u; radius: width / 2
                    color: eye.closed ? root.ink : "white"
                    Behavior on height { NumberAnimation { duration: 80 } }
                    Rectangle {
                        visible: !eye.closed
                        x: (parent.width - width) / 2 + root.look.x * root.u * 1.2; y: (parent.height - height) / 2 + root.look.y * root.u * 1.5
                        width: 2.7 * root.u; height: width; radius: width / 2; color: "#101418"
                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }
                Shape {
                    visible: root.mood === "happy"
                    x: -2.6 * root.u; y: -1.5 * root.u
                    width: 5.2; height: 3; scale: root.u; transformOrigin: Item.TopLeft
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: 1.2; strokeColor: root.ink; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: "M0.6 2.6 Q2.6 -0.6 4.6 2.6" } }
                }
            }
        }
        Rectangle { visible: root.mood !== "sleep"; x: 10.6 * root.u; y: 15.2 * root.u; width: 2.8 * root.u; height: root.mood === "worry" ? 2.6 * root.u : root.mood === "happy" ? 1.9 * root.u : 0.9 * root.u; radius: height / 2; color: root.ink; opacity: 0.8 }
    }
    Repeater {      // z z z
        model: root.mood === "sleep" ? 3 : 0
        Text {
            id: z
            required property int index
            property real t: 0
            text: "z"; font.bold: true; color: root.body; font.pixelSize: root.size * (0.16 + 0.06 * index)
            x: root.size * (0.8 + 0.18 * t + 0.05 * Math.sin(t * 9)); y: root.size * (0.12 - 0.55 * t); opacity: Math.sin(Math.PI * t)
            SequentialAnimation on t { running: root.moving; loops: Animation.Infinite; PauseAnimation { duration: z.index * 700 } NumberAnimation { from: 0; to: 1; duration: 2100 } PauseAnimation { duration: (2 - z.index) * 700 } }
        }
    }
}
