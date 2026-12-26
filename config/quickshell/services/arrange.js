.pragma library
// Places screens like tiles: touching, never overlapping. Rects are { id, x, y, w, h } in logical pixels.
function over(a, b) { return a.x < b.x + b.w - 0.5 && b.x < a.x + a.w - 0.5 && a.y < b.y + b.h - 0.5 && b.y < a.y + a.h - 0.5; }
// they share a piece of an edge, so the pointer can cross
function touch(a, b) {
    const span = (p, l, q, m) => Math.min(p + l, q + m) - Math.max(p, q);
    const near = (p, q) => Math.abs(p - q) < 1.5;
    return ((near(a.x + a.w, b.x) || near(b.x + b.w, a.x)) && span(a.y, a.h, b.y, b.h) > 40) || ((near(a.y + a.h, b.y) || near(b.y + b.h, a.y)) && span(a.x, a.w, b.x, b.w) > 40);
}
// the nearest free place beside the others, edges and middles line up when they are close
function dock(r, others, snap) {
    if (others.length === 0) return { x: r.x, y: r.y };
    let best = null, least = Infinity;
    const line = (v, len, from, size) => {
        const lo = from - len + Math.min(len, size) * 0.2, hi = from + size - Math.min(len, size) * 0.2;
        let to = Math.max(lo, Math.min(hi, v)), gap = snap;
        for (const c of [from, from + size - len, from + (size - len) / 2]) if (Math.abs(c - v) < gap) { gap = Math.abs(c - v); to = c; }
        return to;
    };
    for (const o of others) {
        const y = line(r.y, r.h, o.y, o.h), x = line(r.x, r.w, o.x, o.w);
        const c = [[o.x + o.w, y], [o.x - r.w, y], [x, o.y + o.h], [x, o.y - r.h]];
        // corners between two others
        for (const p of others) if (p !== o) c.push([o.x + o.w, p.y + p.h], [o.x + o.w, p.y - r.h], [o.x - r.w, p.y + p.h], [o.x - r.w, p.y - r.h]);
        for (const [a, b] of c) {
            const t = { x: Math.round(a), y: Math.round(b), w: r.w, h: r.h };
            if (others.some(q => over(t, q)) || !others.some(q => touch(t, q))) continue;
            const d = (t.x - r.x) * (t.x - r.x) + (t.y - r.y) * (t.y - r.y);
            if (d < least) { least = d; best = t; }
        }
    }
    return best ?? { x: Math.max(...others.map(o => o.x + o.w)), y: others[0].y };
}
// everything in a valid place again; `last` (an id) is placed after the ones that stay together
function settle(rects, last, snap) {
    const wait = rects.map(r => Object.assign({}, r)), done = [];
    const away = r => done.length ? Math.min(...done.map(d => Math.abs(d.x + d.w / 2 - r.x - r.w / 2) + Math.abs(d.y + d.h / 2 - r.y - r.h / 2))) : 0;
    const stands = r => done.length === 0 || (!done.some(d => over(d, r)) && done.some(d => touch(d, r)));
    while (wait.length) {
        let pick = null;
        // the ones that already stand right go first, so they stay where they are
        const may = wait.filter(r => r.id !== last || wait.length === 1), right = may.filter(stands);
        for (const r of right.length ? right : may) if (!pick || away(r) < away(pick)) pick = r;
        wait.splice(wait.indexOf(pick), 1);
        if (!stands(pick)) { const p = dock(pick, done, snap); pick.x = p.x; pick.y = p.y; }
        done.push(pick);
    }
    const x = Math.min(...done.map(r => r.x)), y = Math.min(...done.map(r => r.y));
    done.forEach(r => { r.x = Math.round(r.x - x); r.y = Math.round(r.y - y); });
    return done;
}
// scales that give whole pixels, so nothing is blurry
function scales(w, h) {
    const gcd = (a, b) => b ? gcd(b, a % b) : a, g = gcd(w * 120, h * 120), out = [];
    for (let k = 120; k <= 480; k++) if (g % k === 0 && w * 120 / k >= 800 && h * 120 / k >= 480) out.push(k / 120);
    return out;
}
// the one that gives letters a normal size, from the size in millimetres
function best(m, laptop) {
    const all = scales(m.width, m.height);
    if (!all.length) return 1;
    if (!(m.physicalWidth > 60)) return m.width >= 3840 ? 2 : 1;
    let want = m.width / (m.physicalWidth / 25.4) / (laptop ? 122 : 100);
    if (m.physicalWidth > 1000) want = Math.max(want, m.width / 1920);      // a television, seen from the sofa
    return all.reduce((a, b) => Math.abs(b - want) < Math.abs(a - want) ? b : a);
}
