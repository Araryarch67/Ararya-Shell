#!/usr/bin/env bash
# One to ten screens, on made-up ones: which are on, where they stand, and that it never goes dark.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; J=$S/../services/arrange.js
H=$S/../../hypr/displays.lua; [ -e "$H" ] || H=$HOME/.config/hypr/displays.lua
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
L=$(command -v lua || command -v luajit || true); run=(nvim -l); [ -z "$L" ] || run=("$L")
cat > "$T/t.lua" <<'X'
local file, wrong = arg[1], 0
local function try(what, data, names, want, lid)
    local got = {}
    package.loaded["displays-data"] = nil; package.preload["displays-data"] = function() return data end
    io.popen = function() return { read = function() return lid and "state: closed" or "state: open" end, close = function() end } end
    hl = { monitor = function(r) if r.output ~= "" then got[r.output] = r.disabled and "off" or r.mirror and ("=" .. r.mirror) or r.position end end,
        get_monitors = function() local l = {}; for _, n in ipairs(names) do l[#l + 1] = { name = n[1], description = n[2], height = 1080, enabled = true } end; return l end,
        exec_cmd = function() end, timer = function() end, bind = function() end, on = function() end, dsp = {} }
    dofile(file)
    local say = {}
    for _, n in ipairs(names) do say[#say + 1] = tostring(got[n[1]]) end
    say = table.concat(say, " ")
    if say ~= want then print("FAIL " .. what .. ": " .. say); wrong = 1 else print("ok   " .. what) end
end
local E, A, B, C, D = { "eDP-1", "Panel" }, { "DP-1", "Ann" }, { "DP-2", "Bob" }, { "DP-3", "Cat" }, { "HDMI-A-1", "Dan" }
try("one", {}, { E }, "0x0")
try("five beside each other", {}, { E, A, B, C, D }, "0x0 auto auto auto auto")
try("five where you put them", { places = { ["Ann|Bob|Cat|Dan"] = { ["eDP-1"] = "9x9", Ann = "1x0", Bob = "2x0", Cat = "3x0", Dan = "4x0" } } }, { E, D, C, B, A }, "9x9 4x0 3x0 2x0 1x0")
try("five show the same", { modes = { ["Ann|Bob|Cat|Dan"] = "mirror" } }, { E, A, B, C, D }, "0x0 =eDP-1 =eDP-1 =eDP-1 =eDP-1")
try("only the others", { modes = { ["Ann|Bob|Cat|Dan"] = "external" } }, { E, A, B, C, D }, "off auto auto auto auto")
try("only the laptop", { modes = { ["Ann|Bob|Cat|Dan"] = "internal" } }, { E, A, B, C, D }, "0x0 off off off off")
try("each set has its own mode", { modes = { Ann = "mirror", ["Ann|Bob"] = "extend" } }, { E, A, B }, "0x0 auto auto")
try("a mode from before still counts", { modes = { Ann = "external" } }, { E, A }, "off auto")
try("one of them switched off", { monitors = { Bob = { off = true } } }, { E, A, B, C }, "0x0 auto off auto")
try("it comes back when it is the only one", { monitors = { Bob = { off = true } }, modes = { Bob = "external" } }, { E, B }, "off auto")
try("never all of them off", { monitors = { Ann = { off = true }, Bob = { off = true } }, modes = { ["Ann|Bob"] = "external" } }, { E, A, B }, "0x0 off off")
try("a closed laptop", {}, { E, A, B }, "off auto auto", true)
try("a desktop computer, all of the same kind", { modes = { ["DP-2|DP-3"] = "external" } }, { { "DP-1", "Same" }, { "DP-2", "Same" }, { "DP-3", "Same" } }, "off auto auto")
os.exit(wrong)
X
"${run[@]}" "$T/t.lua" "$H" || no "modes"
cat > "$T/t.qml" <<X
import QtQuick
import "file://$(realpath "$J")" as A
QtObject { Component.onCompleted: {
    let seed = 7, bad = 0; const rnd = n => { seed = (seed * 1103515245 + 12345) % 2147483648; return Math.floor(seed / 65536) % n; };
    const kinds = [[1600, 1000], [1920, 1080], [2560, 1440], [1080, 1920], [3440, 1440]];
    for (let i = 0; i < 1800; i++) {
        const n = 2 + i % 9, l = []; for (let k = 0; k < n; k++) { const s = kinds[rnd(5)]; l.push({ id: "s" + k, x: rnd(9000) - 3000, y: rnd(5000) - 2000, w: s[0], h: s[1] }); }
        const to = A.settle(l, i % 3 ? "s" + rnd(n) : "", 140), seen = [to[0]];
        for (let more = true; more;) { more = false; for (const r of to) if (!seen.includes(r) && seen.some(o => A.touch(o, r))) { seen.push(r); more = true; } }
        if (to.length !== n || seen.length !== n || to.some((a, p) => to.some((b, q) => p < q && A.over(a, b))) || Math.min(...to.map(r => r.x)) !== 0 || Math.min(...to.map(r => r.y)) !== 0) bad++;
        const again = A.settle(to, "", 140); if (again.some(r => { const o = to.find(q => q.id === r.id); return o.x !== r.x || o.y !== r.y; })) bad++;
    }
    console.warn("BAD", bad); Qt.callLater(Qt.quit);
} }
X
QT_LOGGING_RULES= QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen timeout 40 /usr/lib/qt6/bin/qml "$T/t.qml" > "$T/o" 2>&1 || true
grep -q 'BAD 0$' "$T/o" && ok "two to ten screens never overlap, and the pointer reaches every one" || { cat "$T/o"; no "places"; }
