import QtQuick
import qs.config

// Keyboard control for everything inside `within`. Put it last in a window or panel and hand it the keys:
//   Keys.onPressed: ev => nav.press(ev)
//   Keys.onReleased: ev => nav.release(ev)
// Tab goes through all controls in order, arrows go to the nearest one that way, Enter or Space presses it.
// A control is any visible item with `navStop: true`. It can offer:
//   press()     Enter or Space           letGo()   the key came up again
//   nudge(n)    left and right, or up and down with `navUpright: true`
//   take()      when something inside it should get the focus (a text box)
//   remove()    Delete                   navFirst  where Tab starts
Item {
    id: root
    property Item within: parent
    property bool on: false                 // the ring shows; the mouse hides it
    property bool eager: true               // arrows also work when nothing has been chosen yet
    property rect last: Qt.rect(0, 0, 0, 0)
    anchors.fill: parent
    z: 1000

    function isIn(it, top) { for (; it; it = it.parent) if (it === top) return true; return false; }
    function current() {
        for (let it = root.Window.activeFocusItem; it && it !== within; it = it.parent) if (it.navStop === true) return isIn(it, within) ? it : null;
        return null;
    }
    function rect(it) { return it.mapToItem(root, 0, 0, it.width, it.height); }
    function cut(a, b) { const x = Math.max(a.x, b.x), y = Math.max(a.y, b.y); return Qt.rect(x, y, Math.min(a.x + a.width, b.x + b.width) - x, Math.min(a.y + a.height, b.y + b.height) - y); }
    // every control that can be reached; what a closed or cut off part hides is left out
    function stops() {
        const found = [];
        const look = (it, clip, flicks) => {
            if (!it.visible || !it.enabled || it.opacity < 0.05 || it === root) return;
            if (it.navStop === true && it.width > 3 && it.height > 3) {
                const r = rect(it), c = Qt.point(r.x + r.width / 2, r.y + r.height / 2);
                if (!clip || c.x >= clip.x - 1 && c.y >= clip.y - 1 && c.x <= clip.x + clip.width + 1 && c.y <= clip.y + clip.height + 1) found.push({ it, r, flicks });
            }
            if (it.contentItem && it.contentY !== undefined && it.contentHeight !== undefined) flicks = flicks.concat([it]);       // it scrolls, so nothing in it is out of reach
            else if (it.clip) { const r = rect(it); clip = clip ? cut(clip, r) : r; if (clip.width < 1 || clip.height < 1) return; }
            const kids = it.children;
            for (let i = 0; i < kids.length; i++) look(kids[i], flicks.length && it === flicks[flicks.length - 1] ? null : clip, flicks);
        };
        look(within, null, []);
        return found;
    }
    function go(stop) {
        if (!stop) return;
        const it = stop.it;
        for (const v of stop.flicks) if (v.keyNavigationEnabled) v.keyNavigationEnabled = false;       // a list would take the arrows for itself
        if (it.take) it.take(); else it.forceActiveFocus(Qt.TabFocusReason);
        on = true;
        show(it, stop.flicks);
        chase.restart();
    }
    function step(n) {
        const all = stops(), now = current(), i = all.findIndex(s => s.it === now);
        if (!all.length) return;
        if (i < 0) { go(n > 0 ? all.find(s => s.it.navFirst === true) ?? all[0] : all[all.length - 1]); return; }
        // a long list is one step for Tab; the arrows go through it
        const list = s => { const v = s.flicks[s.flicks.length - 1]; return v?.currentIndex !== undefined ? v : null; };
        const here = list(all[i]);
        let j = (i + n + all.length) % all.length;
        while (here && j !== i && list(all[j]) === here) j = (j + n + all.length) % all.length;
        const into = list(all[j]);
        go(into && into !== here ? all.find(s => list(s) === into) : all[j]);
    }
    function move(dx, dy) {
        const all = stops(), now = current(), mine = all.find(s => s.it === now);
        if (!mine && !on) { step(1); return; }
        const f = mine?.r ?? last;
        const mid = r => dx ? r.x + r.width / 2 : r.y + r.height / 2;
        const d = dx + dy;
        let best = null, least = Infinity;
        for (const s of all) {
            if (s.it === now) continue;
            // scrolled out of a list we are not in: not there for the arrows
            const far = s.flicks.find(k => !mine?.flicks.includes(k));
            if (far) { const v = rect(far); const cy = s.r.y + s.r.height / 2, cx = s.r.x + s.r.width / 2; if (cy < v.y || cy > v.y + v.height || cx < v.x || cx > v.x + v.width) continue; }
            const r = s.r;
            const a = dx ? [f.x, f.x + f.width, r.x, r.x + r.width, f.y, f.y + f.height, r.y, r.y + r.height] : [f.y, f.y + f.height, r.y, r.y + r.height, f.x, f.x + f.width, r.x, r.x + r.width];
            if ((mid(r) - mid(f)) * d < 4) continue;
            const inside = r.x >= f.x - 1 && r.y >= f.y - 1 && r.x + r.width <= f.x + f.width + 1 && r.y + r.height <= f.y + f.height + 1;
            const gap = d > 0 ? a[2] - a[1] : a[0] - a[3];
            if (gap < -8 && !inside) continue;
            const side = Math.max(0, a[6] - a[5], a[4] - a[7]);
            const off = Math.abs((a[4] + a[5]) / 2 - (a[6] + a[7]) / 2);
            const score = Math.max(0, gap) + side * 3 + off * 0.12 + (s.it.navFirst === true ? -30 : 0);
            if (score < least) { least = score; best = s; }
        }
        go(best);
    }
    // scrolls until there is room around it, so the next one in a list exists too. A list may sit in a page that scrolls.
    function show(it, flicks) {
        let moved = 0;
        for (let i = flicks.length - 1, n = 0; i >= 0 && n < 2; i--, n++) {
            const v = flicks[i], y = it.mapToItem(v.contentItem, 0, 0).y - moved, room = Math.min(90, v.height / 4);
            const lo = v.originY ?? 0, hi = Math.max(lo, lo + v.contentHeight - v.height);
            let to = v.contentY;
            if (y - room < to) to = y - room; else if (y + it.height + room > to + v.height) to = Math.min(y - 8, y + it.height + room - v.height);
            to = Math.max(lo, Math.min(hi, to));
            if (Math.abs(to - v.contentY) < 1) continue;
            moved += to - v.contentY;
            const a = n ? outer : scroll;
            a.stop(); a.target = v; a.to = to; a.start();
        }
    }
    function still() { scroll.stop(); outer.stop(); }         // the page is about to be another one
    component Roll: Anim { property: "contentY"; type: Anim.Decel; duration: 220 * Config.speed; onFinished: target?.returnToBounds() }
    Roll { id: scroll }
    Roll { id: outer }

    // true when the key was for us
    function press(ev) {
        const now = current(), focus = root.Window.activeFocusItem;
        const typing = focus?.cursorPosition !== undefined, mods = ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
        for (const a of [scroll, outer]) if (a.running) { a.complete(); a.target?.forceLayout?.(); }
        const k = ev.key;
        let did = true;
        if (mods) did = false;
        else if (k === Qt.Key_Tab) step(1);
        else if (k === Qt.Key_Backtab) step(-1);
        else if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k)) {
            const dx = k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : 0, dy = k === Qt.Key_Up ? -1 : k === Qt.Key_Down ? 1 : 0;
            if (typing && dx) did = false;
            else if (!on && !now && !eager) did = false;
            else if (!on && now && !typing) { on = true; chase.restart(); }
            else if (now?.nudge && (now.navUpright ? dy : dx)) { now.nudge(now.navUpright ? -dy : dx); chase.restart(); }
            else move(dx, dy);
        } else if (!on || !now || typing) did = false;
        else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(k)) { if (!ev.isAutoRepeat) now.press?.(); chase.restart(); }
        else if (k === Qt.Key_Delete && now.remove) now.remove();
        else did = false;
        if (did) ev.accepted = true;
        return did;
    }
    function release(ev) {
        if (ev.isAutoRepeat || ![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(ev.key)) return;
        current()?.letGo?.();
    }

    HoverHandler {
        parent: root.within      // on us, above everything, it would keep the pointer from all the buttons below
        property point was
        onPointChanged: {
            const p = point.position;
            if (Math.abs(p.x - was.x) + Math.abs(p.y - was.y) < 3) return;
            was = p;
            if (!chase.running) root.on = false;
        }
    }

    // one ring that glides from control to control
    function follow(jump) {
        const it = current();
        if (it) {
            const r = rect(it), m = 3;
            root.last = r;
            const to = [r.x - m, r.y - m, r.width + 2 * m, r.height + 2 * m, Math.min((it.navRadius ?? it.radius ?? 8) + m, r.height / 2 + m)];
            const k = jump || !ring.live || Config.speed === 0 ? 1 : 1 - Math.pow(0.000001, frame.frameTime / Config.speed / 0.55);
            ring.x += (to[0] - ring.x) * k; ring.y += (to[1] - ring.y) * k; ring.width += (to[2] - ring.width) * k; ring.height += (to[3] - ring.height) * k; ring.radius += (to[4] - ring.radius) * k;
        }
        ring.live = !!it && on;
    }
    onOnChanged: if (on) chase.restart(); else ring.live = false
    Timer { id: chase; interval: 700 * Config.speed + 60; onTriggered: root.follow(true) }
    FrameAnimation { id: frame; running: chase.running && root.on; onTriggered: root.follow(false) }
    Timer { running: root.on; interval: 250; repeat: true; onTriggered: {       // it moved or went away by itself
        const it = root.current();
        if (!it) { if (!chase.running) ring.live = false; return; }
        const r = root.rect(it);
        if (!ring.live || Math.abs(r.x - 3 - ring.x) + Math.abs(r.y - 3 - ring.y) + Math.abs(r.width + 6 - ring.width) > 2) chase.restart();
    } }
    Rectangle {
        id: ring
        property bool live: false
        color: "transparent"
        border { width: 2; color: Theme.text }
        opacity: live ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { Anim { type: Anim.Effects } }
    }
}
