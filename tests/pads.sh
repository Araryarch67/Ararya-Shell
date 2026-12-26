#!/usr/bin/env bash
# Keys, mouse and gamepad for Android: layouts, the fingers they become, and the way into the emulator, which a small HTTP/2 server stands in for.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); mkdir -p "$T/home" "$T/run"
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_RUNTIME_DIR=$T/run ARARYA_VMS=$T/home/VMs ARARYA_INPUT_SYS=$T/sys ARARYA_INPUT_DEV=$T/dev; unset HYPRLAND_INSTANCE_SIGNATURE
N=""; trap '[ -z "$N" ] || kill $N 2>/dev/null || true; rm -rf "$T"' EXIT
r() { python3 -I "$S/pads.py" "$@" || true; }; v() { python3 -Ic "import json,sys; d=json.load(sys.stdin); print(($1))"; }

echo "== layouts"
[ "$(r list | v 'len(d["layouts"]), all(0 <= i["x"] <= 1 for l in d["layouts"] for i in l["items"]), d["pads"]')" = "(6, True, [])" ] && ok "six that come along" || no "list"
[ "$(r list | v '[(l["id"], k) for l in d["layouts"] for k in {x for i in l["items"] for x in [i["key"], *i.get("keys", [])] if x} if sum(k in [i["key"], *i.get("keys", [])] for i in l["items"]) > 1]')" = "[]" ] && ok "no key does two things" || no "doubled"
r save '{"id":"moba","name":"MOBA","items":[{"kind":"tap","x":7,"y":"no","key":"Q","pad":"nonsense","more":1},{"kind":"evil"},{"kind":"stick","keys":["W"]}]}' | grep -q done && [ "$(r list | v '[(l["items"][0]["x"], l["items"][0]["y"], l["items"][0]["pad"], "more" in l["items"][0], len(l["items"]), l["changed"]) for l in d["layouts"] if l["id"] == "moba"]')" = "[(1.0, 0.5, '', False, 2, True)]" ] && ok "yours is kept, and only what belongs in it" || no "save"
r remove moba >/dev/null; [ "$(r list | v '[l["changed"] for l in d["layouts"] if l["id"] == "moba"]')" = "[False]" ] && ok "back to how it came" || no "remove"
r save '{"name":"My Game","items":[]}' | grep -q my-game && r list | grep -q '"own": true' && r save '{"name":" "}' | grep -q "Give it a name" && ok "one of your own" || no "own"
mkdir -p "$T/sys/event3/device/capabilities" "$T/sys/event4/device/capabilities" "$T/dev"; echo "Test Pad" > "$T/sys/event3/device/name"; echo "7cdb000000000000 0 0 0 0" > "$T/sys/event3/device/capabilities/key"; echo Keys > "$T/sys/event4/device/name"; echo "402000000 3803078f800d001 feffffdfffefffff fffffffffffffffe" > "$T/sys/event4/device/capabilities/key"; mkfifo "$T/dev/event3"
[ "$(r list | v '[(p["name"], p["open"]) for p in d["pads"]]')" = "[('Test Pad', True)]" ] && ok "finds the gamepad, and leaves keyboards alone" || no "gamepad"

echo "== fingers"
python3 -I - "$S" <<'P' || no "fingers"
import sys, time; sys.path.insert(0, sys.argv[1]); import pads
log = []; sent = []; h = pads.Hand(lambda i, x, y, on: log.append((i, round(x, 3), round(y, 3), on)), sent.append); h.view = (2000, 1000)
def ok(t, c):
    if not c: print("FAIL", t, log); sys.exit(1)
    print("ok  ", t); log.clear()
R = {l["id"]: l["items"] for l in pads.READY}; h.layout(R["shooter"])
h.press("Space", True); h.press("R", True); h.press("Space", False); ok("two buttons at once, each its own finger", [(l[0], l[3]) for l in log] == [(1, True), (2, True), (1, False)]); h.lift(); log.clear()
h.press("W", True); a = log[-1]; h.press("D", True); b = log[-1]; h.press("W", False); h.press("D", False); ok("WASD walks, also at an angle, and lets go", a[1:3] == (.17, .54) and b[1] > .23 and b[2] < .6 and log[-1][3] is False and sum(not l[3] for l in log) == 1)
ok("F1 catches the mouse and lets it go", h.press("F1", True) and h.locked and not h.press("F1", False) and h.press("F1", True) and not h.locked)
[h.turn(.03, 0) for _ in range(20)]; ok("the finger that looks starts again before the edge", sum(not l[3] for l in log) >= 2 and all(.4 < l[1] < .95 for l in log)); time.sleep(.3); h.tick(); ok("and leaves when the mouse rests", len(log) == 1 and not log[0][3])
h.press("Esc", True); ok("Android's back button", sent == ["GoBack"] and not log)
h.layout(R["runner"]); h.press("Up", True); t = time.time()
while time.time() - t < .2: h.tick(); time.sleep(.004)
ok("a swipe", log[0][2] == .6 and min(l[2] for l in log) == .38 and log[-1][3] is False)
h.layout(R["moba"]); h.move(1, .5); h.press("Q", True); time.sleep(.03); h.tick(); far = log[-1]; h.move(.5, 0); up = log[-1]; h.press("Q", False); ok("a skill points where the mouse is", far[1] == .87 and up[2] == .69 and log[-1][3] is False)
class P: axes = {}; stick = lambda s, w: s.at if w == "left" else (0, 0)
p = P(); p.at = (1, 0); h.pads = [p]; h.tick(); p.at = (0, 0); h.tick(); h.tick(); ok("the stick of a gamepad walks", log[-2][1] == .25 and log[-1][3] is False)
h.press("A", True, "pad"); h.press("A", False, "pad"); ok("and its buttons press", [l[3] for l in log] == [True, False])
import os, struct
f, g = os.pipe(); os.set_blocking(f, False); ev = lambda *a: os.write(g, b"".join(struct.pack("qqHHi", 0, 0, *e) for e in a))
s = pads.Pad.__new__(pads.Pad); s.fd = f; s.range = {n: (-32768, 32767, 0) for n in (0, 1, 3, 4)} | {2: (0, 255, 0), 5: (0, 255, 0)}; s.axes = {}; s.down = set(); s.right = (3, 4)
ev((1, 0x130, 1), (3, 0x10, -1), (3, 5, 255), (3, 0, 32767), (3, 4, -32768), (1, 0x130, 0), (3, 5, 0), (3, 0x10, 0)); got = s.read()
ok("reads buttons, cross, triggers and sticks", got == [("A", True), ("Left", True), ("RT", True), ("A", False), ("RT", False), ("Left", False)] and s.stick("left")[0] > .95 and s.stick("right")[1] < -.95)
[h.finger(n, .5, .5) for n in range(100, 115)]; ok("never more than ten fingers", max(l[0] for l in log) == 10); h.lift(); ok("nothing stays pressed", not h.fingers and len(h.free) == 10)
q = pads.panel; ok("knows which side of the phone is up", q((0, 9.8), .2, .3) == (.2, .3) and q((9.8, 0), 0, 0) == (1, 0) and q((-9.8, 0), 0, 0) == (0, 1) and q((0, -9.8), 0, 0) == (1, 1))
P

echo "== the way in"
if command -v node >/dev/null; then
    cat > "$T/door.js" <<'J'
const h2 = require("http2"), fs = require("fs"), [token, out] = process.argv.slice(2), s = h2.createServer();
s.on("stream", (st, h) => {
  if (h["authorization"] !== "Bearer " + token) { st.respond({ ":status": 200, "content-type": "application/grpc", "grpc-status": "16" }, { endStream: true }); return; }
  let buf = Buffer.alloc(0); const what = h[":path"];
  st.respond({ ":status": 200, "content-type": "application/grpc" }, { waitForTrailers: true }); st.on("wantTrailers", () => st.sendTrailers({ "grpc-status": "0" }));
  st.on("data", b => { buf = Buffer.concat([buf, b]); while (buf.length >= 5 && buf.length >= 5 + buf.readUInt32BE(1)) { const n = buf.readUInt32BE(1); if (what === "/android.emulation.control.EmulatorController/streamInputEvent") fs.appendFileSync(out, buf.subarray(5, 5 + n).toString("hex") + "\n"); buf = buf.subarray(5 + n); } });
  st.on("end", () => { if (!what.endsWith("/getSensor")) return st.end(); const f = Buffer.alloc(12); [9.8, 0, 0].forEach((v, i) => f.writeFloatLE(v, i * 4)); st.end(Buffer.concat([Buffer.from([0, 0, 0, 0, 16, 26, 14, 10, 12]), f])); });
});
s.listen(0, "127.0.0.1", () => fs.writeFileSync(out + ".port", String(s.address().port)));
J
    node "$T/door.js" key "$T/out" & N=$!; for _ in $(seq 50); do [ -s "$T/out.port" ] && break; sleep .1; done
    python3 -I - "$S" "$T/out" <<'P' || no "door"
import select, struct, sys, time; sys.path.insert(0, sys.argv[1]); import pads
port = int(open(sys.argv[2] + ".port").read()); d = pads.Door(port, "key"); q = d.ask("getSensor"); a = None
for i in range(4000): d.send(pads.touches([(1, i, 5, 1)]))
d.send(pads.button("GoBack")); t = time.time()
while time.time() - t < 1.2:
    if select.select([d.sock], [], [], .1)[0]: d.read()
    a = a or d.answer(q)
g = struct.unpack("<3f", dict(pads.fields(dict(pads.fields(a))[3]))[1]); l = open(sys.argv[2]).read().split(); first = dict(pads.fields(dict(pads.fields(dict(pads.fields(bytes.fromhex(l[7])))[2]))[1]))
assert round(g[0], 1) == 9.8 and len(l) == 4001 and first == {1: 7, 2: 5, 3: 1, 4: 1, 7: 1} and not d.late, (g, len(l), first)
print("ok   four thousand touches in order, and which side is up")
try:
    b = pads.Door(port, "wrong"); [b.read() for _ in range(4)]; sys.exit(1)
except pads.Bad: print("ok   says so when the emulator refuses")
P
else echo "skip  no node here"; fi
