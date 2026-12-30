pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.config
import qs.services

// Notification server. A notification pops up (list), then stays in the notification center (history)
// until it is dealt with. It also stays open for its app, so its buttons and replies keep working there.
// The history lives in the runtime folder: it survives a restart of the shell, and is gone after logging out.
Singleton {
    id: root
    property var list: []            // on screen now, newest first
    property var history: []         // newest first
    property bool hold: false        // the countdown waits while the mouse is over them
    property real seen: 0            // when the center was last open
    property real before: 0          // the time before that: newer ones get a dot
    property var replying: null      // the note whose reply box is open
    readonly property int most: 4
    readonly property bool open: Shell.open === "notifs"
    readonly property int unread: history.filter(t => !t.closing && t.time > seen).length
    readonly property var apps: history.reduce((a, t) => a.includes(t.app) ? a : a.concat([t.app]), [])
    function from(app) { return history.filter(t => t.app === app); }

    // ---- do not disturb: 0 is off, -1 until switched off, otherwise the time it ends
    readonly property real until: Config.s.dnd
    readonly property bool dnd: until !== 0
    function quiet(ms) { Config.s.dnd = ms; }
    function morning() { const d = new Date(); if (d.getHours() >= 7) d.setDate(d.getDate() + 1); d.setHours(7, 0, 0, 0); return d.getTime(); }
    Timer { running: root.until > 0; interval: 10000; repeat: true; triggeredOnStart: true; onTriggered: if (Date.now() >= root.until) root.quiet(0) }

    function add(n) {
        const same = history.concat(list).find(t => t.n === n);
        if (same) { same.sync(); return; }
        const t = note.createObject(root, { n: n });
        const own = n.appName.startsWith("Ararya");
        if (Focus.quiet && !t.critical && !own) Focus.miss(t.app, t.title);
        if (!n.transient) {
            history = [t].concat(history);
            tidy();
        }
        if (open && !n.transient) { seen = Date.now(); return; }
        if (!t.critical && (!Config.s.toasts || dnd || Focus.quiet && !own)) {
            t.gone = true;
            if (n.transient || n.expireTimeout > 0) n.expire();
            if (!history.includes(t)) t.destroy(1000);
            return;
        }
        pop(t);
    }
    function pop(t) {
        if (list.includes(t)) return;
        t.gone = false; t.count();
        list = [t].concat(list);
        list.filter(x => !x.gone && !x.critical).slice(most).forEach(x => x.leave(false));
    }
    // the card has left the screen
    function drop(t) { list = list.filter(x => x !== t); if (!history.includes(t)) t.destroy(1000); else if (!t.n) t.settle(); }
    // out of the center as well
    function forget(t) {
        if (!history.includes(t)) return;
        t.closing = true;
        gone.restart();
    }
    Timer {
        id: gone
        interval: 300 * Config.speed + 40
        onTriggered: {
            const out = root.history.filter(t => t.closing);
            root.history = root.history.filter(t => !t.closing);
            out.forEach(t => { t.end(); if (!root.list.includes(t)) t.destroy(1000); });
        }
    }
    function clear() { list.forEach(t => t.leave(true)); history.forEach(t => forget(t)); }
    function clearApp(app) { from(app).forEach(t => forget(t)); }
    function reply(t) { replying = t; if (!open) Shell.show("notifs"); }
    function tidy() {
        history.slice(30).forEach(t => t.end());      // old ones become plain text, so no app waits forever
        history.slice(100).forEach(t => { if (!list.includes(t)) t.destroy(1000); });
        if (history.length > 100) history = history.slice(0, 100);
    }
    onOpenChanged: {
        if (open) { before = seen; list.forEach(t => t.leave(false)); } else replying = null;
        seen = Date.now();
    }

    // only plain marks stay in what other programs write. No pictures, so nothing is loaded from the internet, also not from a tag inside a tag
    function tame(s) { let was; do { was = s; s = s.replace(/<(?![\/!?a-z])/gi, "&lt;").replace(/<(?!\/?(b|i|u|a|br)\b)[^>]*(>|$)/gi, ""); } while (s !== was); return s.trim(); }

    // ---- kept for the next start of the shell
    onHistoryChanged: if (ready) save.restart()
    onSeenChanged: if (ready) save.restart()
    property bool ready: false
    FileView {
        id: file
        path: `${Quickshell.env("XDG_RUNTIME_DIR") || Quickshell.env("HOME") + "/.cache"}/ararya-notifs-${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "0"}.json`
        blockLoading: true
        printErrors: false
    }
    Timer { id: save; interval: 500; onTriggered: file.setText(JSON.stringify({ seen: root.seen, list: root.history.filter(t => !t.closing).map(t => t.plain()) })) }
    Component.onCompleted: {
        try {
            const d = JSON.parse(file.text());
            seen = d.seen; before = d.seen;
            history = history.concat(d.list.map(x => note.createObject(root, Object.assign({ gone: true }, x))));
        } catch (e) {}
        ready = true;
    }

    NotificationServer {
        keepOnReload: false
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        onNotification: n => { n.tracked = true; root.add(n); }
    }

    component Note: QtObject {
        id: t
        property var n: null             // nothing once the app or the user has closed it
        property bool gone: false        // not on screen, or on its way out
        property bool closing: false     // leaving the center
        property string app
        property string title
        property string body
        property string image
        property string icon
        property bool critical: false
        property var actions: []         // the app's own, and { reply: true } for an answer
        property var main: null
        property string hint
        property string about            // what it tells about, so it can leave with that
        property string go               // a page of the shell that a click opens, also for one from before a restart
        readonly property bool opens: go !== "" || live && !!main
        property int wait: 5000
        property real time: Date.now()
        property string words            // to notice real changes: numbers do not count
        readonly property bool live: !!n && !closing

        function path(s) {
            if (!s) return "";
            return s.startsWith("/") ? "file://" + s : (s.includes("://") ? s : Quickshell.iconPath(s, true));
        }
        function plain() { return { app, title, body, image: image.startsWith("image://") && !image.startsWith("image://icon/") ? "" : image, icon, critical, time, go }; }
        function sync() {
            if (!n) return;
            app = n.appName === "notify-send" ? "" : n.appName;
            title = n.summary;
            body = root.tame(n.body);
            image = path(n.image);
            icon = path(n.appIcon) || path(n.desktopEntry ? DesktopEntries.byId(n.desktopEntry)?.icon : "");
            critical = n.urgency === NotificationUrgency.Critical;
            const own = n.actions.filter(a => a.identifier !== "default" && a.identifier !== "inline-reply" && a.text !== "");
            hint = n.inlineReplyPlaceholder || "Write a reply";
            actions = n.hasInlineReply ? [{ reply: true, text: "Reply" }].concat(own) : own;
            main = n.actions.find(a => a.identifier === "default") ?? null;
            if (app === "Ararya Shell") go = String(n.hints["x-ararya-open"] ?? "");
            about = app === "Ararya Shell" ? String(n.hints["x-ararya-about"] ?? "") : "";
            wait = critical ? 0 : (n.expireTimeout > 0 ? Math.max(2000, n.expireTimeout) : (n.urgency === NotificationUrgency.Low ? 3500 : 6000));
            count();
        }
        function count() { if (wait > 0 && !gone) timer.restart(); }
        // the app wrote something new into a notification that had already left the screen
        function news() {
            const now = (title + "\n" + body).replace(/[\d.,:%]+/g, "#");
            if (now === words) return;
            const first = words === "";
            words = now;
            if (first || !n || closing || !root.history.includes(t)) return;
            time = Date.now();
            root.history = [t].concat(root.history.filter(x => x !== t));
            if (root.open) root.seen = Date.now();
            else if (critical || Config.s.toasts && !root.dnd && !Focus.quiet) root.pop(t);
        }
        function leave(byUser) {
            if (gone) return;
            gone = true;
            if (byUser) { root.forget(t); if (n && !root.history.includes(t)) n.dismiss(); }
            else if (n && (n.transient || n.expireTimeout > 0)) n.expire();
        }
        function run(action) {
            if (action?.reply) { root.reply(t); return; }
            if (!action && go === "updates") { Shell.updatesPage = 0; Shell.updates = true; }
            if (!action && go === "new") { Shell.updatesPage = 3; Shell.updates = true; }
            const stay = n?.resident ?? false;
            if (n) action?.invoke();
            if (stay) return;
            if (!gone) leave(true); else root.forget(t);
        }
        function answer(text) {
            if (!n || text.trim() === "") return;
            const stay = n.resident;
            n.sendInlineReply(text.trim());
            root.replying = null;
            if (!stay) root.forget(t);
        }
        function end() { if (n) n.dismiss(); }
        function settle() { actions = []; main = null; if (image.startsWith("image://") && !image.startsWith("image://icon/")) image = ""; }
        property Timer timer: Timer { interval: Math.max(1, t.wait); running: false; onTriggered: root.hold ? restart() : t.leave(false) }
        property Timer change: Timer { interval: 300; onTriggered: t.news() }
        property Connections link: Connections {
            target: t.n
            function onClosed() {
                t.n = null;
                if (!t.gone) t.gone = true;
                else if (!root.list.includes(t)) t.settle();
                if (root.replying === t) root.replying = null;
            }
            function onSummaryChanged() { t.sync(); t.change.restart(); }
            function onBodyChanged() { t.sync(); t.change.restart(); }
            function onImageChanged() { t.sync(); }
            function onActionsChanged() { t.sync(); }
        }
        Component.onCompleted: { sync(); words = (title + "\n" + body).replace(/[\d.,:%]+/g, "#"); }
    }
    Component { id: note; Note {} }
}
