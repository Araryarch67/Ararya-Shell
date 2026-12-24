import QtQuick
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import QtMultimedia
import Quickshell

// Lock screen look, taken from the qylock theme "R1999_2" by Darkkal44 (GPL-3.0).
// github.com/Darkkal44/qylock

Item {
    // Wayland Cursor Fix
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.ArrowCursor
        z: -1
    }
    id: root
    property bool busy: false          // password is being checked
    signal submit(string password)
    signal power(string action)
    function fail(message) { errText.text = message; passInput.text = ""; passInput.forceActiveFocus() }
    readonly property real s: height / 1080

    // Colors
    readonly property color fg:         "#fdfaf2" 
    readonly property color gold:       "#c9a063" 
    readonly property color orbitClr:    "#ffffff" 
    
    // State
    property bool interactionMode: false 

    FontLoader {
        id: titleFont
        source: "font/Cinzel-Bold.ttf"
    }

    // Background
    Rectangle { anchors.fill: parent; color: "#000000"; z: -1000 }
    
    // the wallpaper, seen when there is no bg.mp4 next to this file
    Image { anchors.fill: parent; z: -600; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: Quickshell.env("ARARYA_LOCK_WALLPAPER") ? "file://" + Quickshell.env("ARARYA_LOCK_WALLPAPER").split("/").map(encodeURIComponent).join("/") : "" }

    MediaPlayer { 
        id: player; source: Qt.resolvedUrl("bg.mp4"); autoPlay: true; videoOutput: bgVideo; loops: MediaPlayer.Infinite
        Component.onCompleted: player.play()
    }
    
    VideoOutput { id: bgVideo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop; z: -500 }
    
    Rectangle { 
        id: dimOverlay
        anchors.fill: parent; z: -300
        color: "#000000"
        opacity: root.interactionMode ? 0.75 : 0.4
        Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
    }

    // Clock
    Item {
        id: cornerClock
        anchors.left: parent.left; anchors.leftMargin: 80 * s
        anchors.top: parent.top; anchors.topMargin: 60 * s
        width: 300 * s; height: 80 * s; z: 1000
        opacity: root.interactionMode ? 0.3 : 1.0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        
        Row {
            spacing: 12 * s
            Text {
                id: hhLab
                text: Qt.formatTime(new Date(), "HH:mm")
                font.family: titleFont.name; font.pixelSize: 64 * s; font.letterSpacing: 4 * s; color: root.fg
                layer.enabled: true; layer.effect: DropShadow { color: "#aa000000"; radius: 10 }
            }
            Rectangle { width: 1.2 * s; height: 40 * s; color: root.gold; opacity: 0.8; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 1 * s
                Text { text: Qt.formatDate(new Date(), "dddd").toUpperCase(); font.family: titleFont.name; font.pixelSize: 14 * s; font.letterSpacing: 4 * s; color: root.gold }
                Text { text: Qt.formatDate(new Date(), "MMM dd").toUpperCase(); font.family: titleFont.name; font.pixelSize: 10 * s; font.letterSpacing: 3 * s; color: root.fg; opacity: 0.6 }
            }
        }
        Timer { 
            interval: 1000; running: true; repeat: true
            onTriggered: { hhLab.text = Qt.formatTime(new Date(), "HH:mm") }
        }
    }

    // Logo
    Image {
        id: mainLogo
        source: "logo.png"
        width: 650 * s; fillMode: Image.PreserveAspectFit; anchors.centerIn: parent
        opacity: root.interactionMode ? 0.15 : 1.0; z: 100
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
    }
    Text {
        visible: mainLogo.status === Image.Error
        anchors.centerIn: parent; z: 100; opacity: mainLogo.opacity
        text: "ARARYA"; font.family: titleFont.name; font.pixelSize: 110 * s; font.letterSpacing: 34 * s; color: root.fg
        layer.enabled: true; layer.effect: DropShadow { color: "#aa000000"; radius: 18 }
    }

    // Interface
    Item {
        id: promptZone
        anchors.bottom: parent.bottom; anchors.bottomMargin: 150 * s
        anchors.horizontalCenter: parent.horizontalCenter
        width: 800 * s; height: 260 * s; z: 200

        Item {
            id: startPrompt
            anchors.fill: parent; opacity: root.interactionMode ? 0 : 1.0; visible: opacity > 0
            scale: startMa.containsMouse ? 1.05 : 1.0
            Behavior on opacity { NumberAnimation { duration: 400 } }
            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            Item {
                id: startOrbit
                anchors.centerIn: parent; width: 320 * s; height: 90 * s; rotation: -10
                Shape {
                    anchors.fill: parent; opacity: 0.15
                    ShapePath {
                        strokeWidth: 1.2; strokeColor: root.orbitClr; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 160 * s; centerY: 45 * s; radiusX: 160 * s; radiusY: 45 * s; startAngle: 0; sweepAngle: 360 }
                    }
                }
                Rectangle {
                    width: 6 * s; height: 6 * s; radius: 3 * s; color: root.orbitClr; opacity: 0.6
                    property real t: 0
                    NumberAnimation on t { from: 0; to: Math.PI * 2; duration: 9000; loops: Animation.Infinite; running: !root.interactionMode }
                    x: (160 * s) + (160 * s * Math.cos(t)) - (width / 2); y: (45 * s) + (45 * s * Math.sin(t)) - (height / 2)
                }
            }
            Text {
                text: "START"; font.family: titleFont.name; font.pixelSize: 28 * s; font.letterSpacing: 14 * s; color: root.fg
                anchors.centerIn: parent; layer.enabled: true; layer.effect: DropShadow { color: "#aa000000"; radius: 12 }
            }
            MouseArea { id: startMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.startInteraction() }
        }

        Item {
            id: inputZone
            anchors.fill: parent; opacity: root.interactionMode ? 1.0 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 400 } }

            Item {
                id: userSwitcher
                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                width: 500 * s; height: 60 * s
                
                Text {
                    id: userLabel
                    text: (Quickshell.env("USER") || "").toUpperCase()
                    font.family: titleFont.name; font.pixelSize: 32 * s; font.letterSpacing: 10 * s; color: root.fg
                    anchors.centerIn: parent; layer.enabled: true; layer.effect: DropShadow { color: "#aa000000"; radius: 15 } 
                }
            }

            Column {
                anchors.top: userSwitcher.bottom; anchors.topMargin: 20 * s
                anchors.horizontalCenter: parent.horizontalCenter; width: parent.width; spacing: 10 * s
                
                Item {
                    width: 600 * s; height: 60 * s; anchors.horizontalCenter: parent.horizontalCenter
                    TextInput {
                        id: passInput; width: Math.min(contentWidth + 10, 350 * s); height: parent.height; anchors.centerIn: parent; clip: true
                        verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignLeft
                        echoMode: TextInput.Password; passwordCharacter: "✦"; font.family: titleFont.name; font.pixelSize: 32 * s; font.letterSpacing: 15 * s; color: root.fg
                        selectionColor: root.gold; readOnly: root.busy; onTextEdited: errText.text = ""
                        Keys.onEscapePressed: { text = ""; root.interactionMode = false; root.forceActiveFocus() }
                        cursorVisible: false; cursorDelegate: Item { width: 0; height: 0 }
                        onAccepted: doLogin()
                        Keys.onReturnPressed: (event) => { if (root.interactionMode) { doLogin(); event.accepted = true } }
                        Keys.onEnterPressed: (event) => { if (root.interactionMode) { doLogin(); event.accepted = true } }
                        property bool wasClicked: false
                        
                        Rectangle {
                            id: cursorRect; width: 2.2 * s; height: 32 * s; color: root.gold; anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(passInput.cursorRectangle.x - (width / 2), passInput.width - width))
                            opacity: (passInput.focus && root.interactionMode && (passInput.text.length > 0 || passInput.wasClicked)) ? 1.0 : 0
                            SequentialAnimation {
                                loops: Animation.Infinite; running: cursorRect.opacity > 0
                                NumberAnimation { target: cursorRect; property: "opacity"; from: 1; to: 0.1; duration: 450 }
                                NumberAnimation { target: cursorRect; property: "opacity"; from: 0.1; to: 1; duration: 450 }
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: { passInput.forceActiveFocus(); passInput.wasClicked = true } }
                    }
                }
                Rectangle { width: 350 * s; height: 1.2 * s; color: root.gold; opacity: 0.5; anchors.horizontalCenter: parent.horizontalCenter }
                Text {
                    id: errText; height: 15 * s; verticalAlignment: Text.AlignTop
                    text: ""; color: "#ff4444"; font.family: titleFont.name; font.pixelSize: 14 * s; font.letterSpacing: 2 * s; anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    // Rara keeps watch
    Rara {
        id: rara
        anchors { left: parent.left; leftMargin: 84 * s; bottom: parent.bottom; bottomMargin: 80 * s }
        z: 1000; size: 58 * s; opacity: 0.92
        mood: errText.text !== "" ? "worry" : root.busy ? "work" : root.interactionMode ? "idle" : "sleep"
        look: root.interactionMode ? Qt.point(Math.min(1, 0.3 + passInput.length * 0.06), -0.3) : Qt.point(0, 0)
    }

    // System
    Row {
        id: sysCommands
        anchors.right: parent.right; anchors.rightMargin: 100 * s
        anchors.bottom: parent.bottom; anchors.bottomMargin: 80 * s
        spacing: 60 * s; z: 1000
        opacity: root.interactionMode ? 0.3 : 1.0
        Behavior on opacity { NumberAnimation { duration: 600 } }

        Repeater {
            model: [{ id: "restart", text: "REBOOT", action: "reboot" }, { id: "power", text: "SHUTDOWN", action: "poweroff" }]
            delegate: Item {
                width: 200 * s; height: 40 * s
                Text {
                    id: cmdText
                    text: modelData.text; font.family: titleFont.name; font.pixelSize: 15 * s; font.letterSpacing: bMa.containsMouse ? 8 * s : 6 * s; color: bMa.containsMouse ? root.gold : root.fg
                    anchors.right: parent.right; anchors.rightMargin: 25 * s; transformOrigin: Item.Right
                    Behavior on color { ColorAnimation { duration: 300 } }
                    Behavior on font.letterSpacing { NumberAnimation { duration: 450; easing.type: Easing.OutQuart } }
                    layer.enabled: true; layer.effect: DropShadow { color: "#cc000000"; radius: 10 }
                }
                Text {
                    text: "✦"; font.pixelSize: 12 * s; color: root.gold; anchors.verticalCenter: cmdText.verticalCenter
                    anchors.right: parent.right; opacity: bMa.containsMouse ? 1.0 : 0; anchors.rightMargin: bMa.containsMouse ? 0 : -5 * s
                    Behavior on opacity { NumberAnimation { duration: 350 } }
                    Behavior on anchors.rightMargin { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                }
                MouseArea { id: bMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.power(modelData.action) } }
            }
        }
    }

    // Action
    function doLogin() {
        if (!root.interactionMode || root.busy || passInput.text.length === 0) return
        root.submit(passInput.text)
    }
    function startInteraction() { root.interactionMode = true; passInput.forceActiveFocus() }

    focus: true
    Keys.onPressed: (event) => {
        if (root.interactionMode) return
        const plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) startInteraction()
        // the key that wakes the prompt is already the first letter of the password
        else if (plain && event.text.length > 0 && event.text.charCodeAt(0) > 32 && event.text.charCodeAt(0) !== 127) { startInteraction(); passInput.insert(passInput.length, event.text) }
        else return
        event.accepted = true
    }
}
