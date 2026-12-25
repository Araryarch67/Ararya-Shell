import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

// Panel yang keluar dari tepi bingkai dan menyatu dengannya lewat sudut cekung.
// Pola gerak (offsetScale, pudar, ukuran mengikuti isi) dari caelestia-shell (GPL-3.0).
Item {
    id: root
    property string edge: "bottom"       // top, bottom, right
    property bool open: false
    property Component content
    property alias panel: panel
    property alias hovered: hover.hovered
    property alias grabbed: grab.pressed

    signal pulled()                      // dragged further into the screen
    signal held()                        // the same drag goes on, or you keep holding it there
    property var away: null              // what happens when it is dragged back, instead of closing everything
    property bool low: false             // with edge "right": down in the corner
    property bool tall: false            // with edge "right": from the top of the screen to the bottom
    property real inset: 0               // with edge "right": another panel is between this one and the edge
    property bool brisk: false           // takes the size of new content quickly and without a bounce
    property bool quiet: false           // leaves the keyboard to the other panel
    readonly property bool side: edge === "right"
    readonly property int outer: Theme.padding - Theme.frame   // jarak isi ke bingkai
    readonly property int tail: 60        // bagian yang tersembunyi di balik tepi, menutup celah saat memantul
    property real offsetScale: open ? 0 : 1
    readonly property bool shown: offsetScale < 0.999
    readonly property real slide: Config.calm ? 0 : offsetScale      // with less motion it fades in place
    readonly property real veil: Config.calm ? 1 - Math.min(1, offsetScale) : 1
    readonly property real depth: side ? width - Theme.edgeR - inset - panel.x
        : (edge === "top" ? panel.y + panel.height - Theme.edgeT : height - Theme.edgeB - panel.y)
    property real spread: open || Config.calm ? 1 : 0        // follows a little behind the slide
    readonly property real neck: 0.42 + 0.58 * spread
    readonly property real corner: Math.max(0, Math.min(Theme.radius * (1 + 1.4 * Math.max(0, 1 - spread)), depth))
    Behavior on spread { Anim { duration: (root.open ? 680 : 420) * Config.speed; easing.bezierCurve: root.open ? [0.3, 0.1, 0.1, 1.06, 0.6, 1.015, 0.75, 1, 0.9, 1, 1, 1] : [0.3, 0, 0.3, 1, 1, 1] } }

    // the keyboard comes back to it when the other panel leaves
    function take() { if (open && !quiet && loader.item) loader.item.forceActiveFocus(); }
    onOpenChanged: take()
    onQuietChanged: take()

    anchors.fill: parent
    Behavior on offsetScale { Anim { type: Config.calm ? Anim.Effects : Anim.Spatial } }

    Rectangle {
        id: panel
        readonly property real w: (loader.item?.implicitWidth ?? 0) + Theme.padding + (root.side ? root.outer : Theme.padding)
        readonly property real h: (loader.item?.implicitHeight ?? 0) + Theme.padding + (root.side ? Theme.padding : root.outer)
        property bool animate: false
        visible: root.shown
        opacity: root.veil
        color: Theme.base
        Behavior on color { CAnim {} }

        width: root.side ? bodyW + root.tail : bodyW * root.neck
        height: root.tall ? root.height - Theme.edgeT - Theme.edgeB : root.side ? bodyH * root.neck : bodyH + root.tail
        property real bodyW: w
        property real bodyH: h
        Behavior on bodyW { enabled: panel.animate; Anim { type: root.brisk ? Anim.Decel : Anim.Spatial; duration: (root.brisk ? 240 : 500) * Config.speed } }
        Behavior on bodyH { enabled: panel.animate; Anim { type: root.brisk ? Anim.Decel : Anim.Spatial; duration: (root.brisk ? 240 : 500) * Config.speed } }

        x: root.side ? root.width - Theme.edgeR - bodyW + (bodyW + Theme.edgeR) * root.slide - root.inset - tug
            : Theme.edgeL + (root.width - Theme.edgeL - Theme.edgeR - width) / 2
        y: root.side ? (root.low ? root.height - Theme.edgeB - height : root.tall ? Theme.edgeT : Theme.edgeT + (root.height - Theme.edgeT - Theme.edgeB - height) / 2)
            : (root.edge === "top" ? Theme.edgeT - root.tail - (bodyH + Theme.edgeT) * root.slide + tug
                : root.height - Theme.edgeB - bodyH + (bodyH + Theme.edgeB) * root.slide - tug)

        topLeftRadius: root.edge === "top" || root.tall ? 0 : Theme.radius
        topRightRadius: root.edge === "bottom" ? Theme.radius : 0
        bottomLeftRadius: root.edge === "bottom" || root.low || root.tall ? 0 : Theme.radius
        bottomRightRadius: root.edge === "top" ? Theme.radius : 0

        HoverHandler { id: hover }
        // it gives a little when you drag it: into the screen for more, back to its edge to close it
        property real tug: 0
        NumberAnimation { id: back; target: panel; property: "tug"; to: 0; duration: 260 * Config.speed; easing.type: Easing.OutBack }
        MouseArea {
            id: grab
            anchors.fill: parent
            property point from
            property bool done: false
            property real d: 0
            Timer { id: hold; interval: 600; onTriggered: if (grab.d > 70) root.held() }
            function way(m) { const p = mapToItem(root, m.x, m.y); return root.side ? from.x - p.x : root.edge === "top" ? p.y - from.y : from.y - p.y; }
            onPressed: m => { from = mapToItem(root, m.x, m.y); done = false; back.stop(); }
            onPositionChanged: m => {
                d = way(m);
                if (done) { if (hold.running && d > 270) { hold.stop(); root.held(); } return; }
                panel.tug = Config.calm ? 0 : Math.max(-30, Math.min(34, d * 0.35));
                if (d > 70) { done = true; back.restart(); root.pulled(); hold.start(); } else if (d < -70) { done = true; back.restart(); if (root.away) root.away(); else Shell.close(); }
            }
            onReleased: { hold.stop(); back.restart(); }
            onCanceled: { hold.stop(); back.restart(); }
        }

        // isi dipotong mengikuti panel selama ukurannya berubah
        Item {
            clip: true
            width: root.side ? panel.bodyW : panel.width
            height: root.side ? panel.height : panel.bodyH
            y: root.edge === "top" ? root.tail : 0
            Loader {
                id: loader
                focus: !root.quiet
                x: Theme.padding + (root.side ? 0 : (panel.width - panel.w) / 2)
                y: root.edge === "bottom" ? Theme.padding + panel.bodyH - panel.h : (root.edge === "top" ? root.outer : Theme.padding + (panel.height - panel.h) / 2)
                layer.enabled: root.slide > 0.01 || root.spread < 0.97
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 40; blur: Math.max(0, Math.min(1, 1.2 * (1 - root.spread))) }
                opacity: 1 - root.offsetScale
                scale: 1 - 0.08 * Math.max(0, root.slide)
                transformOrigin: root.side ? Item.Right : (root.edge === "top" ? Item.Top : Item.Bottom)
                active: root.open || root.shown
                sourceComponent: root.content
                onLoaded: { if (!root.quiet) item.forceActiveFocus(); settle.restart(); }
                Keys.onEscapePressed: Shell.close()
            }
        }
        // ukuran awal langsung terpasang; perubahan sesudahnya dianimasikan
        Timer { id: settle; interval: 60; onTriggered: panel.animate = true }
        Connections {
            target: root
            function onShownChanged() { if (!root.shown) panel.animate = false; }
        }
    }

    // sudut cekung di kedua sisi pertemuan dengan bingkai
    Corner {
        opacity: root.veil
        size: root.shown ? root.corner : 0
        rotation: root.edge === "top" || root.tall ? 90 : 180
        x: root.tall ? panel.x - size : root.side ? root.width - Theme.edgeR - root.inset - size : panel.x - size
        y: root.tall ? Theme.edgeT : root.side ? panel.y - size : (root.edge === "top" ? Theme.edgeT : root.height - Theme.edgeB - size)
    }
    Corner {
        opacity: root.veil
        size: root.shown ? root.corner : 0
        rotation: root.edge === "top" ? 0 : (root.edge === "bottom" ? 270 : root.low || root.tall ? 180 : 90)
        x: root.low || root.tall ? panel.x - size : root.side ? root.width - Theme.edgeR - root.inset - size : panel.x + panel.width
        y: root.low || root.tall ? root.height - Theme.edgeB - size : root.side ? panel.y + panel.height : (root.edge === "top" ? Theme.edgeT : root.height - Theme.edgeB - size)
    }
}
