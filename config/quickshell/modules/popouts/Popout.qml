import QtQuick
import QtQuick.Effects
import qs.config
import qs.components
import qs.services

// Panel di sebelah bar, sejajar ikon yang diklik, di sisi mana pun bar berada (pola popout caelestia-shell, GPL-3.0)
Item {
    id: root
    property string wanted: ""       // nama panel, kosong bila tertutup
    property alias panel: panel
    readonly property bool grabbed: press.active
    readonly property bool held: over.hovered || press.active
    readonly property bool open: wanted !== ""
    property string name: ""
    property real offsetScale: open ? 0 : 1
    readonly property bool shown: offsetScale < 0.999
    readonly property real slide: Config.calm ? 0 : offsetScale
    readonly property real veil: Config.calm ? 1 - Math.min(1, offsetScale) : 1
    readonly property int tail: 40
    readonly property real corner: Math.max(0, Math.min(Theme.radius * (1 + 1.4 * Math.max(0, 1 - spread)), depth))
    readonly property real depth: ({ left: panel.x + panel.width - Theme.edgeL, right: width - Theme.edgeR - panel.x, top: panel.y + panel.height - Theme.edgeT, bottom: height - Theme.edgeB - panel.y })[Theme.bar]
    anchors.fill: parent
    Behavior on offsetScale { Anim { type: Config.calm ? Anim.Effects : Anim.Spatial } }
    property real spread: open || Config.calm ? 1 : 0        // the height follows a little behind the slide
    Behavior on spread { Anim { duration: (root.open ? 640 : 400) * Config.speed; easing.bezierCurve: root.open ? [0.3, 0.1, 0.1, 1.06, 0.6, 1.015, 0.75, 1, 0.9, 1, 1, 1] : [0.3, 0, 0.3, 1, 1, 1] } }

    onWantedChanged: {
        if (wanted === "" || wanted === name) return;
        if (shown) swap.restart(); else name = wanted;
    }
    SequentialAnimation {
        id: swap
        Anim { target: loader; property: "opacity"; to: 0; type: Anim.Effects; duration: 120 }
        ScriptAction { script: if (root.wanted !== "") root.name = root.wanted }
        Anim { target: loader; property: "opacity"; to: 1; type: Anim.Effects }
    }

    Rectangle {
        id: panel
        readonly property real w: (loader.item?.width ?? 0) + 32
        readonly property real h: (loader.item?.implicitHeight ?? 0) + 32
        property bool animate: false
        property real bodyW: w
        property real bodyH: h
        property real mid: Shell.popAt > 0 ? Shell.popAt : (Theme.flat ? root.width : root.height) * 0.8
        Behavior on bodyW { enabled: panel.animate; Anim {} }
        Behavior on bodyH { enabled: panel.animate; Anim {} }
        Behavior on mid { enabled: panel.animate; Anim {} }
        readonly property int lim: Theme.frame + Theme.radius
        visible: root.shown
        opacity: root.veil
        color: Theme.base
        readonly property real neck: 0.4 + 0.6 * root.spread
        width: Theme.flat ? bodyW * neck : bodyW + root.tail
        height: Theme.flat ? bodyH + root.tail : bodyH * neck
        x: Theme.bar === "left" ? Theme.edgeL - root.tail - (bodyW + 4) * root.slide : Theme.bar === "right" ? root.width - Theme.edgeR - bodyW + (bodyW + 4) * root.slide : Math.max(lim, Math.min(root.width - lim - width, mid - width / 2))
        y: Theme.bar === "top" ? Theme.edgeT - root.tail - (bodyH + 4) * root.slide : Theme.bar === "bottom" ? root.height - Theme.edgeB - bodyH + (bodyH + 4) * root.slide : Math.max(lim, Math.min(root.height - lim - height, mid - height / 2))
        topLeftRadius: Theme.bar === "right" || Theme.bar === "bottom" ? Theme.radius : 0
        topRightRadius: Theme.bar === "left" || Theme.bar === "bottom" ? Theme.radius : 0
        bottomLeftRadius: Theme.bar === "right" || Theme.bar === "top" ? Theme.radius : 0
        bottomRightRadius: Theme.bar === "left" || Theme.bar === "top" ? Theme.radius : 0
        MouseArea { anchors.fill: parent }
        HoverHandler { id: over }
        PointHandler { id: press }
        Item {
            x: Theme.bar === "left" ? root.tail : 0; y: Theme.bar === "top" ? root.tail : 0
            width: Theme.flat ? panel.width : panel.bodyW; height: Theme.flat ? panel.bodyH : panel.height
            clip: true
            opacity: 1 - root.offsetScale
            Loader {
                id: loader
                x: 16 + (Theme.flat ? (panel.width - panel.bodyW) / 2 : 0); y: 16 + (Theme.flat ? 0 : (panel.height - panel.bodyH) / 2)
                layer.enabled: root.slide > 0.01 || root.spread < 0.97
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 40; blur: Math.max(0, Math.min(1, 1.2 * (1 - root.spread))) }
                focus: true
                active: root.shown || root.open
                source: root.name === "" ? "" : ({ audio: "Audio.qml", network: "Network.qml", bluetooth: "Blue.qml", battery: "Power.qml", window: "Window.qml", tray: "Tray.qml", usb: "Usb.qml" })[root.name] ?? ""
                onLoaded: { item.forceActiveFocus(); settle.restart(); Qt.callLater(() => cascade.run(loader.item)); }
                Keys.onEscapePressed: Shell.close()
                Keys.onPressed: ev => nav.press(ev)
                Keys.onReleased: ev => nav.release(ev)
            }
            Navigator { id: nav; within: loader }
        }
        Cascade { id: cascade; dx: ({ left: -26, right: 26 })[Theme.bar] ?? 0; dy: ({ top: -26, bottom: 26 })[Theme.bar] ?? 0 }
        Timer { id: settle; interval: 60; onTriggered: panel.animate = true }
        Connections {
            target: root
            function onShownChanged() { if (!root.shown) panel.animate = false; }
        }
    }
    // before and after it, along the bar
    Corner {
        opacity: root.veil; size: root.shown ? root.corner : 0
        rotation: ({ left: 270, right: 180, top: 90, bottom: 180 })[Theme.bar]
        x: Theme.bar === "left" ? Theme.edgeL : Theme.bar === "right" ? root.width - Theme.edgeR - size : panel.x - size
        y: Theme.bar === "top" ? Theme.edgeT : Theme.bar === "bottom" ? root.height - Theme.edgeB - size : panel.y - size
    }
    Corner {
        opacity: root.veil; size: root.shown ? root.corner : 0
        rotation: ({ left: 0, right: 90, top: 0, bottom: 270 })[Theme.bar]
        x: Theme.bar === "left" ? Theme.edgeL : Theme.bar === "right" ? root.width - Theme.edgeR - size : panel.x + panel.width
        y: Theme.bar === "top" ? Theme.edgeT : Theme.bar === "bottom" ? root.height - Theme.edgeB - size : panel.y + panel.height
    }
}
