pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.config
import qs.services

// Server notifikasi. Setiap notifikasi dibungkus Toast supaya isinya tetap ada selama animasi keluar.
Singleton {
    id: root
    property var list: []            // terbaru di depan
    property bool hold: false        // penghitung waktu berhenti selama disorot
    readonly property int most: 4

    function add(n) {
        const same = list.find(t => t.n === n && !t.gone);
        if (same) { same.sync(); return; }
        const critical = n.urgency === NotificationUrgency.Critical;
        if (!Config.s.toasts && !critical) { n.expire(); return; }
        if (Focus.quiet && !critical && !n.appName.startsWith("Ararya")) { Focus.miss(n.appName === "notify-send" ? "" : n.appName, n.summary); n.expire(); return; }
        const t = toast.createObject(root, { n: n });
        list = [t].concat(list);
        list.filter(x => !x.gone && !x.critical).slice(most).forEach(x => x.leave(false));
    }
    function drop(t) { list = list.filter(x => x !== t); t.destroy(1000); }
    function clear() { list.forEach(t => t.leave(true)); }

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => { n.tracked = true; root.add(n); }
    }

    component Toast: QtObject {
        id: t
        property var n
        property bool gone: false
        property string app
        property string title
        property string body
        property string image
        property string icon
        property bool critical
        property var actions: []
        property var main: null
        property int wait: 5000
        readonly property date time: new Date()

        function path(s) {
            if (!s) return "";
            return s.startsWith("/") ? "file://" + s : (s.includes("://") ? s : Quickshell.iconPath(s, true));
        }
        function sync() {
            if (!n || gone) return;
            app = n.appName === "notify-send" ? "" : n.appName;
            title = n.summary;
            body = n.body.replace(/<img[^>]*>/gi, "").trim();   // gambar dari internet tidak dimuat
            image = path(n.image);
            icon = path(n.appIcon);
            critical = n.urgency === NotificationUrgency.Critical;
            actions = n.actions.filter(a => a.identifier !== "default" && a.text !== "");
            main = n.actions.find(a => a.identifier === "default") ?? null;
            wait = critical ? 0 : (n.expireTimeout > 0 ? Math.max(2000, n.expireTimeout) : (n.urgency === NotificationUrgency.Low ? 3500 : 6000));
            if (wait > 0) timer.restart();
        }
        function leave(byUser) {
            if (gone) return;
            gone = true;
            if (n) byUser ? n.dismiss() : n.expire();
        }
        function run(action) {
            if (gone) return;
            const stay = n?.resident ?? false;
            action?.invoke();
            if (!stay) leave(true);
        }
        property Timer timer: Timer { interval: Math.max(1, t.wait); running: t.wait > 0 && !root.hold && !t.gone; onTriggered: t.leave(false) }
        property Connections link: Connections {
            target: t.gone ? null : t.n
            function onClosed() { t.gone = true; }
            function onSummaryChanged() { t.sync(); }
            function onBodyChanged() { t.sync(); }
            function onImageChanged() { t.sync(); }
            function onActionsChanged() { t.sync(); }
        }
        Component.onCompleted: sync()
    }
    Component { id: toast; Toast {} }
}
