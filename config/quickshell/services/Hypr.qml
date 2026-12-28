pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import "hyprschema.js" as Schema

// Every Hyprland setting. Changes are checked by Hyprland itself, then kept in hypr/gui-data.lua,
// which hypr/gui.lua applies on top of the config in hypr/parts.
Singleton {
    id: root
    readonly property var kinds: Schema.kinds
    readonly property var sections: Schema.sections
    readonly property var monitorFields: Schema.monitor
    readonly property var mine: Config.s.hypr      // { config, curves, animations, edits, added }
    readonly property string folder: Quickshell.env("ARARYA_HYPR") || Quickshell.env("HOME") + "/.config/hypr"

    property var raw: []
    property var seen: ({})          // what the config declares itself
    property var leaves: []          // animations as they are now
    property var devices: []
    property string broken: ""       // errors from the config files
    property var errors: ({})        // option: message

    // ---- options
    FileView { id: stubs; path: "/usr/share/hypr/stubs/hl.meta.lua"; blockLoading: true; printErrors: false }
    readonly property var kindOf: {
        const map = {};
        const find = /---@field \['([^']+)'\] (\S+)/g;
        for (let m; (m = find.exec(stubs.text())) !== null;) map[m[1]] = m[2];
        return map;
    }
    function luaKey(name) { return name.replace(/:/g, ".").replace(/-/g, "_"); }
    function typeOf(o) {
        const t = kindOf[luaKey(o.name)] ?? "";
        const d = o.default;
        if (typeof d === "boolean") return "bool";
        if (Array.isArray(d)) return "vec";
        if (typeof d === "number") return t.startsWith("integer") || (t === "" && Number.isInteger(d)) ? "int" : "float";
        if (t.includes("CssGap")) return "gaps";
        if (t.includes("Gradient") || /deg$/.test(d)) return "gradient";
        if (/^([0-9a-f]{8}|-1)$/.test(d) && /col|tint/.test(o.name)) return "color";
        return "string";
    }
    function rgba(argb) { return /^[0-9a-f]{8}$/i.test(argb) ? `rgba(${argb.slice(2)}${argb.slice(0, 2)})` : ""; }     // "": not set
    function read(type, v) {
        if (type === "string") return /^\[\[.*\]\]$/.test(v) ? "" : String(v);
        if (type === "color") return rgba(v);
        if (type === "gradient") {
            const p = String(v).split(" ");
            return { colors: p.filter(c => /^[0-9a-f]{8}$/i.test(c)).map(rgba), angle: parseFloat(p.find(c => /deg$/.test(c)) ?? "0") };
        }
        if (type === "gaps") { const p = String(v).split(" ").map(Number); return { top: p[0], right: p[1], bottom: p[2], left: p[3] }; }
        return v;
    }
    readonly property var options: raw.map(o => {
        const type = typeOf(o);
        const map = o.map ? o.map.map(e => ({ name: nice(Object.keys(e)[0]), value: Object.values(e)[0] })).sort((a, b) => a.value - b.value) : null;
        const list = Schema.choices[o.name] ?? map ?? [];
        return {
            name: o.name, key: luaKey(o.name), title: Schema.title(o.name), head: Schema.head(o.name),
            note: o.description.charAt(0).toUpperCase() + o.description.slice(1),
            type: list.length > 0 && type === "int" ? "enum" : type, options: list,
            min: o.min ?? null, max: o.max ?? null, value: read(type, o.current), usual: list.find(e => e.value === read(type, o.default))?.name ?? show(type, read(type, o.default)), blocked: Schema.never[o.name] ?? ""
        };
    })
    function pairs(list) { const o = {}; for (const [k, v] of list) o[k] = v; return o; }     // no Object.fromEntries here
    function nice(s) { s = s.replace(/_/g, " "); return s.charAt(0).toUpperCase() + s.slice(1); }
    function show(type, v) {
        if (v === undefined || v === null) return "";
        if (type === "bool") return v ? "on" : "off";
        if (type === "gradient") return v.colors ? v.colors.map(hex).join(" ") + (v.colors.length > 1 ? ` ${v.angle ?? 0}\u00b0` : "") : String(v);
        if (type === "color") return hex(v);
        if (type === "gaps") { if (typeof v !== "object") return String(v); const p = [v.top ?? 0, v.right ?? 0, v.bottom ?? 0, v.left ?? 0]; return p.every(x => x === p[0]) ? String(p[0]) : p.join(" "); }
        if (type === "vec" || Array.isArray(v)) return Array.isArray(v) ? v.map(x => String(x).replace(/\s+/g, "")).join(" ") : String(v);
        if (type === "map") return typeof v === "object" ? Object.entries(v).map(([k, x]) => `${k}=${x}`).join(", ") : String(v);
        if (type === "float") return String(Number(Number(v).toFixed(4)));
        return String(v);
    }
    // text typed by the user; undefined when it cannot be used
    function parse(type, text) {
        text = text.trim();
        const list = text.split(/[\s,]+/).map(Number);
        if (type === "int") return /^-?\d+$/.test(text) ? Number(text) : undefined;
        if (type === "float") return text !== "" && Number.isFinite(Number(text)) ? Number(text) : undefined;
        if (type === "vec") return list.length === 2 && list.every(Number.isFinite) && text ? list : undefined;
        if (type === "gaps") {
            if (!text || !list.every(Number.isFinite) || ![1, 2, 4].includes(list.length)) return undefined;
            const [t, r = t, b = t, l = r] = list;
            return { top: t, right: r, bottom: b, left: l };
        }
        if (type === "map") {
            const out = {};
            for (const part of text.split(",").map(s => s.trim()).filter(s => s)) {
                const m = /^(\w+)\s*=\s*(.+)$/.exec(part);
                if (!m) return undefined;
                out[m[1]] = m[2] === "true" ? true : m[2] === "false" ? false : Number.isFinite(Number(m[2])) ? Number(m[2]) : m[2];
            }
            return out;
        }
        return text;
    }
    // colors: "rgba(rrggbbaa)", "rgb(rrggbb)", "#rrggbb" to a Qt color
    function qt(c) {
        const m = /([0-9a-f]{6})([0-9a-f]{2})?\)?$/i.exec(String(c));
        return m ? Qt.color(`#${m[2] ?? "ff"}${m[1]}`) : Qt.color("white");
    }
    function hex(c) {
        if (!c) return "";
        const q = qt(c), h = x => Math.round(x * 255).toString(16).padStart(2, "0");
        return "#" + h(q.r) + h(q.g) + h(q.b) + (q.a < 0.998 ? h(q.a) : "");
    }
    function pack(q) { const h = x => Math.round(x * 255).toString(16).padStart(2, "0"); return `rgba(${h(q.r)}${h(q.g)}${h(q.b)}${h(q.a)})`; }

    function changed(o) { return (mine.config ?? {})[o.key] !== undefined; }
    readonly property int count: Object.keys(mine.config ?? {}).length + Object.keys(mine.animations ?? {}).length + Object.keys(mine.curves ?? {}).length
        + Object.values(mine.edits ?? {}).reduce((n, e) => n + Object.keys(e).length, 0) + Object.values(mine.added ?? {}).reduce((n, a) => n + a.length, 0)

    function set(o, v) {
        if (v === "" && o.options.length > 0) { reset(o); return; }     // "Default"
        run(`hl.config({ [${str(o.key)}] = ${lua(v)} })`, err => {
            fail(o.name, err);
            // GTK apps have a switch of their own for this
            if (!err && o.name === "misc:middle_click_paste") Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "gtk-enable-primary-paste", String(v)]);
            if (!err) {
                if (Schema.risky.test(o.name)) attempt(o, v);
                else { put("config", o.key, v); save(false); }
            }
            look.restart();
        }, o.name);
    }
    function reset(o) { fail(o.name, ""); delete trials[o.key]; put("config", o.key, undefined); save(true); }
    function fail(name, message) {
        if ((errors[name] ?? "") === message) return;
        const next = Object.assign({}, errors);
        if (message) next[name] = message; else delete next[name];
        errors = next;
    }

    // ---- risky options are written only after "Keep"
    property var trials: ({})
    property int left: 0
    function attempt(o, v) {
        trials[o.key] = v;
        left = 12;
    }
    function keep() {
        for (const k in trials) put("config", k, trials[k]);
        trials = {}; left = 0;
        save(false);
    }
    function undo() {
        trials = {}; left = 0;
        save(true);          // the file still has the old value
    }
    Timer { running: root.left > 0; interval: 1000; repeat: true; onTriggered: if (--root.left === 0) root.undo() }

    // ---- lists: rules, gestures, devices, variables...
    function items(kind) {
        const edits = (mine.edits ?? {})[kind] ?? {};
        const base = (seen[kind] ?? []).map(s => ({ kind, id: s.id, base: true, original: s.spec, spec: edits[s.id] || s.spec, off: edits[s.id] === false, edited: !!edits[s.id] }));
        const own = ((mine.added ?? {})[kind] ?? []).map((a, i) => { const spec = Object.assign({}, a); delete spec._off; return { kind, index: i, base: false, spec, off: a._off === true, edited: false }; });
        return [...base, ...own];
    }
    function check(kind, spec, done) {
        const call = kinds[kind].call;
        if (kind === "binds") {
            const b = bind(spec);
            if (!b.keys || (!b.command && !b.action)) { done("Fill in the keys and a command or an action."); return; }
            run(`assert(hl.bind(${str(b.keys)}, ${b.command ? `hl.dsp.exec_cmd(${str(b.command)})` : b.action}, ${lua(b.flags)}), "These keys are not valid")`, done);
        } else if (kind === "gestures") // with every modifier held, so it cannot clash with one that exists
            run(`hl.gesture(${lua(Object.assign({}, spec, { mods: "SUPER CTRL ALT SHIFT" }))})`, done);
        else if (call) run(`${call}(${lua(pairs(Object.entries(spec).filter(([k]) => !(kind === "window_rules" && k === "name"))))})`, done);
        else if (kind === "env") done(/^[A-Za-z_]\w*$/.test(spec.name ?? "") ? "" : "The name can only use letters, numbers and _.");
        else done((spec.cmd ?? "") !== "" ? "" : "Fill in the command.");
    }
    function store(item, spec, done) {
        check(item.kind, spec, err => {
            if (!err) {
                if (item.base) edit(item, spec);
                else add(item.kind, item.index, Object.assign({}, spec, item.off ? { _off: true } : {}));
                save(true);
            }
            done(err);
        });
    }
    function edit(item, value) {
        const edits = Object.assign({}, mine.edits), of = Object.assign({}, edits[item.kind]);
        if (value === undefined) delete of[item.id]; else of[item.id] = value;
        edits[item.kind] = of;
        part("edits", edits);
    }
    function add(kind, index, value) {
        const added = Object.assign({}, mine.added), of = [...(added[kind] ?? [])];
        if (value === undefined) of.splice(index, 1); else of[index ?? of.length] = value;
        added[kind] = of;
        part("added", added);
    }
    function toggle(item) {
        if (item.base) edit(item, item.off ? undefined : false);
        else add(item.kind, item.index, Object.assign({}, item.spec, item.off ? {} : { _off: true }));
        save(true);
    }
    function remove(item) { if (item.base) edit(item, undefined); else add(item.kind, item.index, undefined); save(true); }
    function raise(item) {
        const added = Object.assign({}, mine.added), of = [...added[item.kind]];
        of.splice(item.index - 1, 0, of.splice(item.index, 1)[0]);
        added[item.kind] = of;
        part("added", added);
        save(true);
    }
    function bind(spec) {
        const flags = {};
        for (const k in spec) if (!["keys", "command", "action", "description", "_off"].includes(k) && spec[k]) flags[k] = true;
        flags.description = "Custom: " + (spec.description || spec.command || spec.action || "");
        return { keys: (spec.keys ?? "").trim(), command: spec.command || undefined, action: spec.command ? undefined : spec.action, flags };
    }

    // ---- animations and curves
    readonly property var curves: {
        const out = {};
        for (const c of seen.curves ?? []) out[c.id] = { spec: c.spec, base: true, edited: false };
        const own = mine.curves ?? {};
        for (const n in own) out[n] = { spec: own[n], base: !!out[n], edited: true };
        return out;
    }
    function leaf(name) {
        const l = leaves.find(x => x.name === name);
        if (!l) return null;
        const spring = l.bezier.startsWith("spring:");
        return { enabled: l.enabled, speed: l.speed, curve: spring ? l.bezier.slice(7) : l.bezier, style: l.style, own: l.overridden, edited: (mine.animations ?? {})[name] !== undefined };
    }
    function setLeaf(name, a) {
        const kind = curves[a.curve]?.spec.type === "spring" ? "spring" : "bezier";
        const spec = { enabled: a.enabled, speed: Math.max(0.1, a.speed), [kind]: a.curve || "default" };
        if (a.style) spec.style = a.style;
        run(`hl.animation(${lua(Object.assign({ leaf: name }, spec))})`, err => {
            fail("leaf " + name, err);
            if (!err) { put("animations", name, spec); save(false); }
            look.restart();
        }, "leaf " + name);
    }
    function resetLeaf(name) { fail("leaf " + name, ""); put("animations", name, undefined); save(true); }
    function setCurve(name, spec) {
        run(`hl.curve(${str(name)}, ${lua(spec)})`, err => {
            fail("curve " + name, err);
            if (!err) { put("curves", name, spec); save(false); }
        }, "curve " + name);
    }
    function removeCurve(name) { put("curves", name, undefined); save(true); }

    function resetAll() { trials = {}; left = 0; errors = {}; Config.s.hypr = {}; save(true); }

    // ---- storage
    function part(name, value) { const all = Object.assign({}, Config.s.hypr); all[name] = value; Config.s.hypr = all; }
    function put(name, key, value) {
        const p = Object.assign({}, Config.s.hypr[name]);
        if (value === undefined) delete p[key]; else p[key] = value;
        part(name, p);
    }
    function str(s) { return '"' + String(s).replace(/[\x00-\x1f"\\]/g, c => "\\" + String(c.charCodeAt(0)).padStart(3, "0")) + '"'; }
    function lua(v) {
        if (typeof v === "string") return str(v);
        if (typeof v === "number") return Number.isFinite(v) ? String(v) : "0";
        if (v === undefined || v === null) return "nil";
        if (typeof v === "object") {
            if (v.length !== undefined) return "{ " + Array.from(v).map(lua).join(", ") + " }";
            return "{ " + Object.entries(v).filter(([, x]) => x !== undefined && x !== null).map(([k, x]) => `[${str(k)}] = ${lua(x)}`).join(", ") + " }";
        }
        return String(v);
    }
    property bool again: false       // a reload is needed, not only the file
    function save(reload) { again = again || reload; write.restart(); }
    Timer {
        id: write
        interval: 250
        onTriggered: {
            if (writer.running) { restart(); return; }
            const added = {};
            for (const k in root.mine.added ?? {}) added[k] = root.mine.added[k].filter(a => !a._off).map(a => k === "binds" ? root.bind(a) : a);
            const text = "-- Written by Ararya Shell Settings. Applied by gui.lua.\nreturn " + root.lua({ config: root.mine.config ?? {}, curves: root.mine.curves ?? {}, animations: root.mine.animations ?? {}, edits: root.mine.edits ?? {}, added }) + "\n";
            writer.command = ["sh", "-c", 'f="$1/gui-data.lua"; printf %s "$2" > "$f.new" && mv "$f.new" "$f"' + (root.again ? " && hyprctl reload config-only" : ""), "sh", root.folder, text];
            root.again = false;
            writer.running = true;
        }
    }
    Process { id: writer; onExited: look.restart() }

    // one hyprctl at a time; a newer value for the same thing replaces a waiting one
    property var queue: []
    property var job: null
    function run(code, done, tag = "") {
        const old = tag ? queue.findIndex(j => j.tag === tag) : -1;
        if (old >= 0) queue[old] = { code, done, tag }; else queue.push({ code, done, tag });
        next();
    }
    function next() {
        if (job || queue.length === 0) return;
        job = queue.shift();
        ask.command = ["hyprctl", "eval", job.code];
        ask.running = true;
    }
    Process {
        id: ask
        stdout: StdioCollector { id: answer }
        onExited: code => {
            const j = root.job;
            root.job = null;
            const m = /(?:^|\n)error: ([\s\S]*)/.exec(answer.text);
            const said = (m ? m[1] : answer.text).trim().replace(/^[\s\S]*?:-?\d+: (?=\S)/, "").replace(/^error setting '[^']*': /, "").replace(/^hl\.\w+(\("[^"]*"\))?: /, "");
            j.done(code === 0 ? "" : (said.charAt(0).toUpperCase() + said.slice(1) || "Hyprland did not accept this"));
            root.next();
        }
    }

    // ---- reading back
    property bool watched: false     // the page is open
    onWatchedChanged: if (watched) look.restart()
    function refresh() { look.restart(); }
    Timer { id: look; interval: 120; onTriggered: if (root.watched) { if (fetch.running) restart(); else fetch.running = true; } }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") look.restart(); }
    }
    Process {
        id: fetch
        command: ["sh", "-c", 'hyprctl descriptions -j; printf "\\036"; hyprctl animations -j; printf "\\036"; hyprctl devices -j; printf "\\036"; cat "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/ararya-gui.json" 2>/dev/null; printf "\\036"; hyprctl configerrors']
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.split("\x1e");
                const get = (i, d) => { try { return JSON.parse(p[i]); } catch (e) { return d; } };
                const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
                const raw = get(0, root.raw), anim = get(1, [root.leaves])[0], dev = get(2, {}), gui = get(3, {});
                if (!same(raw, root.raw)) root.raw = raw;
                if (!same(anim, root.leaves)) root.leaves = anim;
                const names = [...new Set([...(dev.mice ?? []), ...(dev.keyboards ?? []), ...(dev.touch ?? []), ...(dev.tablets ?? [])].map(d => d.name).filter(n => n))];
                if (!same(names, root.devices)) root.devices = names;
                if (!same(gui.seen ?? {}, root.seen)) root.seen = gui.seen ?? {};
                root.broken = [...(p[4] ?? "").split("\n").filter(l => !l.startsWith("return hl.") && !l.startsWith("assert(hl.")),     // values refused just now
                     ...(gui.problems ?? []).map(x => `${root.kinds[x.kind]?.name ?? x.kind} ${x.name}: ${x.message}`)].filter(s => s).join("\n");
            }
        }
    }
}
