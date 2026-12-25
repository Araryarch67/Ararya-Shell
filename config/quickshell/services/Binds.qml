pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Hyprland shortcuts and the user's changes to them. hypr/shortcuts.lua applies the changes.
Singleton {
    id: root
    property var raw: []
    readonly property var custom: Config.s.binds
    readonly property var order: ["SUPER", "CTRL", "ALT", "SHIFT"]
    readonly property var bits: ({ SUPER: 64, CTRL: 4, ALT: 8, SHIFT: 1 })

    // the number row of keyboards such as AZERTY goes by place (hypr/keyboard.lua): code:10 is the key of 1
    function canon(keys) {
        const parts = keys.split("+").map(s => s.trim().toUpperCase().replace(/^CODE:1(\d)$/, (_, n) => String((Number(n) + 1) % 10))).filter(s => s);
        return [...order.filter(m => parts.includes(m)), ...parts.filter(p => !order.includes(p)).slice(-1)].join(" + ");
    }
    readonly property var back: {
        const r = {};
        for (const id in custom) if (custom[id] !== false) r[canon(custom[id])] = id;
        return r;
    }
    // one entry per shortcut; the ten number keys share a row
    readonly property var entries: {
        const out = [], digits = {};
        for (const b of raw) {
            if (b.key.startsWith("mouse") || b.key.startsWith("switch:") || b.submap) continue;
            const now = canon([...order.filter(m => b.modmask & bits[m]), b.key || "code:" + b.keycode].join(" + "));
            const id = custom[now] === false ? now : (back[now] ?? now);
            const m = /^([^:]+):\s*(.+)$/.exec(b.description);
            const e = { ids: [id], now: now, cat: m ? m[1] : "Other", desc: m ? m[2] : (b.description || "Shortcut"), off: custom[id] === false, changed: custom[id] !== undefined, digits: false };
            const key = id.split(" + ").pop();
            const way = ({ LEFT: "left", RIGHT: "right", UP: "up", DOWN: "down" })[key];
            if (way) e.desc += " " + way;
            if (/^\d$/.test(key)) {
                const g = id.slice(0, -1) + e.desc;
                if (digits[g]) { digits[g].ids.push(id); digits[g].changed = digits[g].changed || e.changed; continue; }
                e.digits = true;
                digits[g] = e;
            }
            out.push(e);
        }
        return out;
    }
    readonly property var groups: {
        const map = new Map();
        for (const e of entries) { if (!map.has(e.cat)) map.set(e.cat, []); map.get(e.cat).push(e); }
        return [...map].map(([name, rows]) => ({ name, rows }));
    }

    // returns an error message, or "" when the change was accepted
    function set(e, mods, key) {
        const next = Object.assign({}, custom), wanted = {};
        for (const id of e.ids) wanted[id] = canon([...mods, e.digits ? id.slice(-1) : key].join(" + "));
        for (const id in wanted) {
            const taken = entries.find(x => !x.off && !x.ids.includes(id) && (x.digits
                ? x.ids.some(i => canon(typeof custom[i] === "string" ? custom[i] : i) === wanted[id]) : x.now === wanted[id]));
            if (taken) return `Already used by ${taken.desc}`;
            if (raw.some(b => b.key.startsWith("mouse") && canon([...order.filter(m => b.modmask & bits[m]), b.key].join(" + ")) === wanted[id])) return "Already in use";
            if (wanted[id] === id) delete next[id]; else next[id] = wanted[id];
        }
        Config.s.binds = next;
        write();
        return "";
    }
    function disable(e) {
        const next = Object.assign({}, custom);
        e.ids.forEach(id => next[id] = false);
        Config.s.binds = next;
        write();
    }
    function reset(e) {
        for (const id of e.ids) {
            const taken = entries.find(x => !x.off && !x.ids.includes(id) && x.now === id);
            if (taken) return `${pretty(id).join(" + ")} is now used by ${taken.desc}`;
        }
        const next = Object.assign({}, custom);
        e.ids.forEach(id => delete next[id]);
        Config.s.binds = next;
        write();
        return "";
    }
    function resetAll() { Config.s.binds = {}; write(); }

    readonly property var names: ({ SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift", LEFT: "\u2190", RIGHT: "\u2192", UP: "\u2191", DOWN: "\u2193", RETURN: "Enter", PRINT: "PrtSc", SPACE: "Space", TAB: "Tab",
        XF86AUDIORAISEVOLUME: "Vol +", XF86AUDIOLOWERVOLUME: "Vol \u2212", XF86AUDIOMUTE: "Mute", XF86AUDIOMICMUTE: "Mic", XF86MONBRIGHTNESSUP: "Bright +", XF86MONBRIGHTNESSDOWN: "Bright \u2212",
        XF86AUDIONEXT: "Next", XF86AUDIOPREV: "Prev", XF86AUDIOPLAY: "Play", XF86AUDIOPAUSE: "Pause" })
    function pretty(keys, digits = false) {
        if (keys === "SUPER + SUPER_L") return ["Super"];
        const p = keys.split(" + ").map(k => names[k] ?? (k.length > 1 && !/^F\d+$/.test(k) ? k[0] + k.slice(1).toLowerCase() : k));
        if (digits) p[p.length - 1] = "0\u20139";
        return p;
    }

    function write() {
        const rows = Object.entries(custom).map(([id, v]) => `    [${JSON.stringify(id)}] = ${v === false ? "false" : JSON.stringify(v)},\n`).join("");
        save.exec(["sh", "-c", 'printf %s "$1" > "$HOME/.config/hypr/shortcuts-data.lua" && hyprctl reload', "sh", `-- Written by Ararya Shell Settings: original keys = new keys, or false for off\nreturn {\n${rows}}\n`]);
    }
    Process { id: save }
    function refresh() { ask.running = true; }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") root.refresh(); }
    }
    Process {
        id: ask
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: { if (!text.startsWith("[")) return; try { root.raw = JSON.parse(text); } catch (e) { console.warn("binds:", e); } } }
    }
}
