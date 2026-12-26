#!/usr/bin/env python3
"""Keyboard, mouse and gamepad for games on the Android of Ararya Emulator: they become fingers on its screen.
  pads.py list                 the layouts, yours and the ones that come along, and the gamepads here (JSON)
  pads.py save JSON            keeps a layout: {id, name, note, items}
  pads.py remove ID            takes one of yours away; one that came along goes back to how it was
  pads.py play NAME [ID]       for the layer over the machine (modules/emulator/Pads.qml): reads what is pressed on stdin, one JSON a line
Places are parts of the screen as you see it, 0 to 1. An item is one of:
  tap    a button, held as long as the key          stick  four keys or a stick, a thumb that walks
  look   the mouse or a stick turns the view        swipe  a flick from the place, dx and dy long
  aim    hold the key, point with the mouse, let go: skills in a MOBA
  key    a button of Android: GoBack, GoHome, AppSwitch
Touches go to the emulator through its own gRPC door, on this computer only and with the key it writes for this user."""
import contextlib, fcntl, json, math, os, re, select, socket, struct, sys, time
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "ararya/pads.json"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
KINDS = ("tap", "stick", "look", "swipe", "aim", "key")
PADS = ("A", "B", "X", "Y", "LB", "RB", "LT", "RT", "L3", "R3", "Start", "Select", "Up", "Down", "Left", "Right")


class Bad(Exception): pass
def tap(x, y, key, pad="", name=""): return dict(kind="tap", x=x, y=y, key=key, pad=pad, name=name)
WALK = dict(kind="stick", x=.17, y=.72, r=.09, keys=["W", "A", "S", "D"], pad="left", name="Move")
BACK = dict(kind="key", x=.22, y=.07, key="Esc", pad="Select", send="GoBack", name="Back")
READY = [
    dict(id="shooter", name="Shooter", note="Walk with WASD, look with the mouse, shoot with its buttons. PUBG Mobile, Free Fire, Call of Duty", wide=True, items=[WALK, dict(kind="look", x=.66, y=.42, speed=1.0, key="F1", pad="right", name="Look around"),
        tap(.87, .66, "Mouse left", "RT", "Shoot"), tap(.93, .44, "Mouse right", "LT", "Aim"), tap(.95, .78, "Space", "A", "Jump"), tap(.88, .9, "C", "B", "Crouch"), tap(.8, .93, "Z", "Down", "Lie down"), tap(.76, .8, "R", "X", "Reload"), tap(.66, .6, "F", "Y", "Pick up"), tap(.45, .92, "1", "LB", "First weapon"), tap(.55, .92, "2", "RB", "Second weapon"), tap(.62, .92, "G", "Up", "Grenade"), tap(.06, .08, "M", "Start", "Map"), tap(.04, .92, "Tab", "Left", "Bag"), BACK]),
    dict(id="moba", name="MOBA", note="Walk with WASD, skills on Q E R that you aim with the mouse. Mobile Legends, Honor of Kings, Wild Rift", wide=True, items=[WALK | {"r": .08},
        tap(.89, .85, "Space", "A", "Attack"), dict(kind="aim", x=.77, y=.89, r=.1, key="Q", pad="X", name="Skill 1"), dict(kind="aim", x=.8, y=.7, r=.1, key="E", pad="Y", name="Skill 2"), dict(kind="aim", x=.9, y=.6, r=.1, key="R", pad="B", name="Ultimate"), dict(kind="aim", x=.68, y=.9, r=.1, key="F", pad="RB", name="Spell"), tap(.6, .92, "H", "LB", "Heal"), tap(.53, .92, "B", "Down", "Recall"), tap(.05, .47, "V", "LT", "Buy"), tap(.95, .08, "Tab", "Start", "Score"), BACK]),
    dict(id="adventure", name="Adventure", note="Walk, look and four skills. Genshin Impact, Wuthering Waves, other open worlds", wide=True, items=[WALK, dict(kind="look", x=.6, y=.4, speed=1.0, key="F1", pad="right", name="Look around"),
        tap(.85, .8, "Mouse left", "X", "Attack"), tap(.94, .84, "Mouse right", "RT", "Sprint"), tap(.93, .64, "Space", "A", "Jump"), tap(.77, .9, "E", "RB", "Skill"), tap(.7, .9, "Q", "Y", "Burst"), tap(.62, .5, "F", "B", "Interact"), tap(.93, .24, "1", "Up", "First character"), tap(.93, .34, "2", "Right", "Second character"), tap(.93, .44, "3", "Down", "Third character"), tap(.05, .06, "M", "Start", "Map"), BACK]),
    dict(id="racing", name="Racing", note="Steer with A and D, gas with W. Asphalt and other races with buttons on the screen", wide=True, items=[tap(.08, .8, "A", "Left", "Left"), tap(.2, .8, "D", "Right", "Right"), tap(.92, .78, "W", "RT", "Gas"), tap(.8, .82, "S", "LT", "Brake"), tap(.9, .5, "Space", "A", "Nitro"), BACK]),
    dict(id="runner", name="Swipes", note="Arrow keys flick up, down, left and right. Subway Surfers, 2048, short videos", wide=False, items=[dict(kind="swipe", x=.5, y=.6, dx=0, dy=-.22, key="Up", pad="Up", name="Up"), dict(kind="swipe", x=.5, y=.45, dx=0, dy=.22, key="Down", pad="Down", name="Down"), dict(kind="swipe", x=.6, y=.55, dx=-.35, dy=0, key="Left", pad="Left", name="Left"), dict(kind="swipe", x=.4, y=.55, dx=.35, dy=0, key="Right", pad="Right", name="Right"), tap(.5, .5, "Space", "A", "Tap"), BACK]),
    dict(id="retro", name="Buttons", note="A cross on the left and four buttons on the right, for platformers and old consoles", wide=True, items=[tap(.07, .75, "Left", "Left", "Left"), tap(.21, .75, "Right", "Right", "Right"), tap(.14, .6, "Up", "Up", "Up"), tap(.14, .9, "Down", "Down", "Down"), tap(.86, .9, "Z", "A", "A"), tap(.94, .76, "X", "B", "B"), tap(.78, .76, "A", "X", "X"), tap(.86, .62, "S", "Y", "Y"), tap(.05, .1, "Q", "LB", "L"), tap(.95, .1, "W", "RB", "R"), tap(.55, .95, "Enter", "Start", "Start"), BACK])]


def store():
    try: d = json.loads(CONF.read_text()); return d if isinstance(d, dict) else {}
    except (OSError, ValueError): return {}
@contextlib.contextmanager
def edit():
    CONF.parent.mkdir(parents=True, exist_ok=True)
    with open(CONF.with_suffix(".lock"), "w") as l:
        fcntl.flock(l, fcntl.LOCK_EX); d = store(); yield d; t = CONF.with_suffix(".new"); t.write_text(json.dumps(d, indent=1, ensure_ascii=False)); t.replace(CONF)
def num(v, a, b, d=0.0):
    try: v = float(v)
    except (TypeError, ValueError): return d
    return float(round(min(b, max(a, v)), 4)) if math.isfinite(v) else d
def clean(d):
    """only what a layout may hold, whatever file it came from"""
    word = lambda t, n=40: " ".join(re.sub(r"[\x00-\x1f]", " ", str(t or "")).split())[:n]
    name = word(d.get("name")); i = re.sub(r"[^a-z0-9-]+", "-", str(d.get("id") or name).lower()).strip("-")[:40]
    if not name or not i: raise Bad("Give it a name")
    out = []
    for it in (d.get("items") or [])[:60]:
        if not isinstance(it, dict) or it.get("kind") not in KINDS: continue
        k = it["kind"]; n = dict(kind=k, x=num(it.get("x"), 0, 1, .5), y=num(it.get("y"), 0, 1, .5), key=word(it.get("key"), 16), pad=word(it.get("pad"), 8), name=word(it.get("name"), 24))
        if k == "stick": keys = [word(x, 16) for x in (it.get("keys") or [])][:4]; n["keys"] = keys + [""] * (4 - len(keys))
        if k in ("stick", "look"): n["pad"] = n["pad"] if n["pad"] in ("left", "right") else ""
        elif n["pad"] not in PADS: n["pad"] = ""
        if k in ("stick", "aim"): n["r"] = num(it.get("r"), .02, .3, .09)
        if k == "look": n["speed"] = num(it.get("speed"), .1, 5, 1.0)
        if k == "swipe": n["dx"], n["dy"] = num(it.get("dx"), -1, 1), num(it.get("dy"), -1, 1)
        if k == "key": n["send"] = it.get("send") if it.get("send") in ("GoBack", "GoHome", "AppSwitch") else "GoBack"
        out.append(n)
    return dict(id=i, name=name, note=word(d.get("note"), 160), wide=bool(d.get("wide", True)), items=out)
def layouts():
    own = {}
    for x in store().get("layouts") or []:
        with contextlib.suppress(Bad, AttributeError): c = clean(x); own[c["id"]] = c
    ready = {x["id"] for x in READY}
    return [(own.get(x["id"]) or clean(x)) | {"own": False, "changed": x["id"] in own} for x in READY] + [x | {"own": True, "changed": False} for i, x in own.items() if i not in ready]
def save(d):
    c = clean(d)
    with edit() as s: s["layouts"] = [x for x in s.get("layouts") or [] if isinstance(x, dict) and x.get("id") != c["id"]] + [c]
    return {"done": True, "id": c["id"]}
def remove(i):
    with edit() as s: s["layouts"] = [x for x in s.get("layouts") or [] if isinstance(x, dict) and x.get("id") != i]; s["games"] = {g: l for g, l in (s.get("games") or {}).items() if l != i or i in {x["id"] for x in READY}}
    return {"done": True}


# ---- gamepads, read straight from the kernel. Only gamepads: their keys are open to whoever sits at the computer, those of a keyboard are not
BTN = {0x130: "A", 0x131: "B", 0x133: "X", 0x134: "Y", 0x136: "LB", 0x137: "RB", 0x138: "LT", 0x139: "RT", 0x13a: "Select", 0x13b: "Start", 0x13d: "L3", 0x13e: "R3", 0x220: "Up", 0x221: "Down", 0x222: "Left", 0x223: "Right"}
SYS = Path(os.environ.get("ARARYA_INPUT_SYS", "/sys/class/input")); DEV = Path(os.environ.get("ARARYA_INPUT_DEV", "/dev/input"))
def gamepads():
    out = []
    for e in sorted(SYS.glob("event*")):
        with contextlib.suppress(OSError, ValueError):
            words = [int(w, 16) for w in (e / "device/capabilities/key").read_text().split()][::-1]
            if len(words) > 4 and words[0x130 // 64] >> (0x130 % 64) & 1: out.append(dict(at=str(DEV / e.name), name=(e / "device/name").read_text().strip(), open=os.access(DEV / e.name, os.R_OK)))
    return out
class Pad:
    def __init__(s, d):
        s.name = d["name"]; s.fd = os.open(d["at"], os.O_RDONLY | os.O_NONBLOCK); s.range = {}; s.axes = {}; s.down = set()
        for a in range(6):
            with contextlib.suppress(OSError):
                b = fcntl.ioctl(s.fd, 0x80184540 + a, bytes(24)); _, lo, hi, _, flat, _ = struct.unpack("6i", b)
                if hi > lo: s.range[a] = (lo, hi, flat)
        # with sticks on Z and RZ the triggers are buttons, as on many Bluetooth ones
        s.right = (3, 4) if 3 in s.range and 4 in s.range else (2, 5)
    def read(s):
        """[(name, down)], and the sticks in s.axes"""
        out = []
        with contextlib.suppress(BlockingIOError):
            b = os.read(s.fd, 24 * 64)
            for i in range(0, len(b) - 23, 24):
                _, _, t, c, v = struct.unpack_from("qqHHi", b, i)
                if t == 1 and c in BTN and v < 2: out += s.set(BTN[c], bool(v))
                elif t == 3 and c in (0x10, 0x11): a, z = (("Left", "Right"), ("Up", "Down"))[c - 0x10]; out += s.set(a, v < 0) + s.set(z, v > 0)
                elif t == 3 and c in s.range:
                    lo, hi, _ = s.range[c]; part = (v - lo) / (hi - lo)
                    if c in (2, 5) and c not in s.right: out += s.set("LT" if c == 2 else "RT", part > .35)
                    else: s.axes[c] = part * 2 - 1
        return out
    def set(s, n, on):
        if on == (n in s.down): return []
        (s.down.add if on else s.down.discard)(n); return [(n, on)]
    def stick(s, side):
        x, y = (s.axes.get(a, 0) for a in ((0, 1) if side == "left" else s.right)); far = math.hypot(x, y)
        if far < .16: return 0, 0
        f = min(1, (far - .16) / .8) / far; return x * f, y * f


# ---- the door of the emulator: gRPC, which is HTTP/2 with small messages. Two calls are all this needs, so no library is asked for
def var(n):
    n &= (1 << 64) - 1; out = b""
    while n > 127: out += bytes([n & 127 | 128]); n >>= 7
    return out + bytes([n])
def field(n, v): return b"" if v == 0 else var(n << 3) + var(v)
def part(n, b): return var(n << 3 | 2) + var(len(b)) + b
def touches(l): return part(2, b"".join(part(1, field(1, x) + field(2, y) + field(3, i) + field(4, p) + field(7, 1)) for i, x, y, p in l))
def button(k): return part(1, field(2, 2) + part(4, k.encode()))
def word(t): return part(1, field(2, 2) + part(5, t.encode()))
def wheel(d): return part(6, field(2, d))
def fields(b):
    o = 0
    def v():
        nonlocal o; n = s = 0
        while True:
            c = b[o]; o += 1; n |= (c & 127) << s; s += 7
            if c < 128: return n
    while o < len(b):
        t = v(); w = t & 7
        if w == 0: x = v()
        elif w == 2: n = v(); x = b[o:o + n]; o += n
        elif w == 5: x = b[o:o + 4]; o += 4
        elif w == 1: x = b[o:o + 8]; o += 8
        else: return
        yield t >> 3, x
class Door:
    BASE = "/android.emulation.control.EmulatorController/"
    def __init__(s, port, token):
        s.token = token; s.sock = socket.create_connection(("127.0.0.1", port), 4); s.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        s.buf = b""; s.next = 1; s.first = 65535; s.room = 65535; s.rooms = {}; s.got = {}; s.ended = set(); s.late = []
        s.sock.sendall(b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n" + s.frame(4, 0, 0, b"")); s.stream = s.open("streamInputEvent")
    def frame(s, kind, flags, stream, b): return struct.pack(">I", len(b))[1:] + bytes([kind, flags]) + struct.pack(">I", stream) + b
    def open(s, what):
        n = s.next; s.next += 2; one = lambda t: (bytes([len(t)]) if len(t) < 127 else b"\x7f" + var(len(t) - 127)) + t
        h = [(b":method", b"POST"), (b":scheme", b"http"), (b":path", (s.BASE + what).encode()), (b":authority", b"localhost"), (b"te", b"trailers"), (b"content-type", b"application/grpc"), (b"user-agent", b"ararya-shell")] + ([(b"authorization", b"Bearer " + s.token.encode())] if s.token else [])
        s.rooms[n] = s.first; s.got[n] = b""; s.sock.sendall(s.frame(1, 4, n, b"".join(b"\x10" + one(a) + one(b) for a, b in h))); return n
    def data(s, n, b, last=False):
        b = b"\0" + struct.pack(">I", len(b)) + b
        if min(s.room, s.rooms[n]) < len(b): return False
        s.room -= len(b); s.rooms[n] -= len(b); s.sock.sendall(s.frame(0, 1 if last else 0, n, b)); return True
    def read(s):
        """what came in. Raises Bad when the door shut"""
        b = s.sock.recv(65536)
        if not b: raise Bad("Android was closed")
        s.buf += b
        while len(s.buf) >= 9:
            size = int.from_bytes(s.buf[:3], "big"); kind, flags = s.buf[3], s.buf[4]; n = int.from_bytes(s.buf[5:9], "big") & 0x7fffffff
            if len(s.buf) < 9 + size: break
            b = s.buf[9:9 + size]; s.buf = s.buf[9 + size:]
            if kind == 0:
                s.got[n] = s.got.get(n, b"") + (b[1:len(b) - b[0]] if flags & 8 else b)
                if size: s.sock.sendall(s.frame(8, 0, 0, struct.pack(">I", size)))
            elif kind == 4 and not flags & 1:
                for i in range(0, size - 5, 6):
                    k, v = struct.unpack_from(">HI", b, i)
                    if k == 4: s.rooms = {x: r + v - s.first for x, r in s.rooms.items()}; s.first = v
                s.sock.sendall(s.frame(4, 1, 0, b""))
            elif kind == 6 and not flags & 1: s.sock.sendall(s.frame(6, 1, 0, b))
            elif kind == 8:
                v = int.from_bytes(b, "big") & 0x7fffffff
                if n: s.rooms[n] = s.rooms.get(n, 0) + v
                else: s.room += v
            elif kind == 7: raise Bad("Android was closed")
            if kind == 3 or kind in (0, 1) and flags & 1: s.ended.add(n)
        if s.stream in s.ended: raise Bad("Android does not take touches from here. Shut the machine down and start it again")
        while s.late and s.data(s.stream, s.late[0]): s.late.pop(0)
    def send(s, b):
        if s.late or not s.data(s.stream, b): s.late.append(b)
    def ask(s, what, b=b""): n = s.open(what); s.data(n, b, True); return n
    def answer(s, n):
        """the message of a call that was asked, once"""
        g = s.got.get(n, b"")
        if len(g) < 5 or len(g) < 5 + int.from_bytes(g[1:5], "big"): return None
        s.got.pop(n); s.rooms.pop(n, None); return g[5:5 + int.from_bytes(g[1:5], "big")]


# ---- fingers
class Hand:
    """turns keys, mouse and sticks into fingers. Places are as you see them; out() gets (finger, x, y, down)"""
    def __init__(s, out, button): s.out = out; s.button = button; s.items = []; s.view = (16, 9); s.held = {}; s.fingers = {}; s.free = list(range(1, 11)); s.locked = False; s.mouse = (.5, .5); s.timed = []; s.pads = []; s.last = time.monotonic()
    def layout(s, items): s.lift(); s.items = items; s.locked = False
    def finger(s, who, x, y, on=True):
        x, y = min(.999, max(.001, x)), min(.999, max(.001, y))
        if on:
            if who not in s.fingers:
                if not s.free: return
                s.fingers[who] = [s.free.pop(0), x, y]
            f = s.fingers[who]; f[1:] = [x, y]; s.out(f[0], x, y, True)
        elif who in s.fingers: f = s.fingers.pop(who); s.free.insert(0, f[0]); s.out(f[0], f[1], f[2], False)
    def lift(s):
        for w in list(s.fingers): s.finger(w, 0, 0, False)
        s.held.clear(); s.timed.clear()
    def wide(s, r): return r, r * s.view[0] / max(1, s.view[1])      # a circle on the screen, r is a part of its width
    def press(s, key, on, by="key"):
        """returns True when the mouse was caught or let go"""
        was = s.locked; s.held[(by, key)] = on
        for n, it in enumerate(s.items):
            if it["kind"] == "stick":
                if by == "key" and key in it["keys"] and key: s.walk(n, it)
                continue
            if (it["key"] if by == "key" else it["pad"]) != key or not key: continue
            k = it["kind"]
            if k == "tap": s.finger(n, it["x"], it["y"], on)
            elif k == "look" and by == "key" and on: s.locked = not s.locked; s.finger(n, 0, 0, False)
            elif k == "key" and on: s.button(it["send"])
            elif k == "swipe" and on and n not in s.fingers:
                t = time.monotonic(); s.finger(n, it["x"], it["y"])
                s.timed += [(t + .012 * i, n, it["x"] + it["dx"] * i / 8, it["y"] + it["dy"] * i / 8, True) for i in range(1, 9)] + [(t + .115, n, 0, 0, False)]
            elif k == "aim":
                if on: s.finger(n, it["x"], it["y"]); s.timed.append((time.monotonic() + .02, n, None, None, True))
                else: s.point(n, it); s.finger(n, 0, 0, False)
        return was != s.locked
    def walk(s, n, it):
        h = lambda i: bool(it["keys"][i]) and s.held.get(("key", it["keys"][i]), False)
        x, y = h(3) - h(1), h(2) - h(0); far = math.hypot(x, y); s.push(n, it, x / far if far else 0, y / far if far else 0)
    def push(s, n, it, x, y):
        rx, ry = s.wide(it["r"])
        if not x and not y: s.finger(n, 0, 0, False); return
        if n not in s.fingers: s.finger(n, it["x"], it["y"])
        s.finger(n, it["x"] + x * rx, it["y"] + y * ry)
    def point(s, n, it):
        """a skill goes where the mouse is, seen from the middle, where the hero stands. Or where the right stick points"""
        if n not in s.fingers: return
        x, y = (s.mouse[0] - .5) * s.view[0], (s.mouse[1] - .5) * s.view[1]; far = math.hypot(x, y); f = min(1, far / (.35 * s.view[1])) / far if far > 4 else 0
        x, y = x * f, y * f
        for p in s.pads:
            a = p.stick("right")
            if a != (0, 0): x, y = a
        rx, ry = s.wide(it["r"]); s.finger(n, it["x"] + x * rx, it["y"] + y * ry)
    def turn(s, dx, dy, only=None):
        """the finger that looks. At its edge it is lifted and starts again in the middle"""
        for n, it in enumerate(s.items):
            if it["kind"] != "look": continue
            if n not in s.fingers: s.finger(n, it["x"], it["y"])
            if n not in s.fingers: return
            _, x, y = s.fingers[n]; x += dx * it["speed"]; y += dy * it["speed"]
            if abs(x - it["x"]) > .2 or abs(y - it["y"]) > .32 or not .01 < x < .99 or not .01 < y < .99: s.finger(n, 0, 0, False); s.finger(n, it["x"], it["y"]); x, y = it["x"] + dx * it["speed"], it["y"] + dy * it["speed"]
            s.finger(n, x, y); s.looked = time.monotonic(); return
    looked = 0
    def move(s, u, v): s.mouse = (u, v); [s.point(n, it) for n, it in enumerate(s.items) if it["kind"] == "aim"]
    def tick(s):
        now = time.monotonic(); step = min(.05, now - s.last); s.last = now
        for t in [t for t in s.timed if t[0] <= now]:
            s.timed.remove(t); _, n, x, y, on = t
            if x is None: s.point(n, s.items[n])
            elif n in s.fingers: s.finger(n, x, y, on)
        for n, it in enumerate(s.items):
            if it["kind"] not in ("stick", "look") or not it["pad"]: continue
            x = y = 0
            for p in s.pads:
                a = p.stick(it["pad"]); x, y = a if a != (0, 0) else (x, y)
            if it["kind"] == "stick":
                if x or y or s.held.get(n): s.push(n, it, x, y)
                s.held[n] = bool(x or y)
            elif x or y: s.turn(x * step * .9, y * step * 1.1)
        if s.looked and now - s.looked > .25:       # nobody looks around: the finger leaves the screen
            s.looked = 0; [s.finger(n, 0, 0, False) for n, it in enumerate(s.items) if it["kind"] == "look"]
    def soon(s): return bool(s.timed or s.looked or any(a for p in s.pads for a in (p.stick("left") + p.stick("right"))) or any(s.held.get(n) for n in range(len(s.items))))


# ---- a round of play
def hypr(cmd):
    at = RUNTIME / "hypr" / os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "") / ".socket.sock"
    with contextlib.suppress(OSError), socket.socket(socket.AF_UNIX) as c:
        c.settimeout(1); c.connect(str(at)); c.sendall(cmd.encode()); out = b""
        while b := c.recv(65536): out += b
        return out.decode(errors="replace")
    return ""
def do(what): return hypr(f"eval hl.dispatch({what})")
def card(pid):
    """what a running emulator says about itself"""
    for d in (RUNTIME / "avd/running", HOME / ".android/avd/running"):
        with contextlib.suppress(OSError): return dict(l.split("=", 1) for l in (d / f"pid_{pid}.ini").read_text().splitlines() if "=" in l)
    return {}
def window(pid):
    """the window with the phone in it, the largest one of the emulator"""
    try: l = json.loads(hypr("j/clients") or "[]"); mons = json.loads(hypr("j/monitors") or "[]")
    except ValueError: return None
    mine = sorted((c for c in l if c["pid"] == pid and c["mapped"]), key=lambda c: -c["size"][0] * c["size"][1])
    if not mine: return None
    c = mine[0]; m = next((m for m in mons if m["id"] == c["monitor"]), None)
    if not m: return None
    turned = m.get("transform", 0) % 2; w, h = (m["height"], m["width"]) if turned else (m["width"], m["height"]); w, h = w / m["scale"], h / m["scale"]
    seen = c["workspace"]["id"] == m["activeWorkspace"]["id"] and not m.get("specialWorkspace", {}).get("id")
    return dict(address=c["address"], x=c["at"][0] - m["x"], y=c["at"][1] - m["y"], w=c["size"][0], h=c["size"][1], screen=m["name"], mx=m["x"], my=m["y"], mw=w, mh=h, room=m.get("reserved", [0, 0, 0, 0]), seen=seen, floating=c["floating"], full=c.get("fullscreen", 0))
def panel(g, u, v):
    """a place as you see it, on the glass of the phone. Gravity says which side is up"""
    x, y = g
    if abs(x) > abs(y): return (1 - v, u) if x > 0 else (v, 1 - u)
    return (u, v) if y >= 0 else (1 - u, 1 - v)
def play(name, want=""):
    import emu; droid = emu.droid(); pid = droid.alive(name)
    if not pid: raise Bad("Start it first")
    say = lambda **k: print(json.dumps(k), flush=True)
    d = card(pid); m = emu.read(name); size = (2560, 1600) if m.get("tablet") else (1080, 2424)
    if not d.get("grpc.port", "").isdigit(): raise Bad("This machine was started before it could take keys. Shut it down and start it again")
    try: door = Door(int(d["grpc.port"]), d.get("grpc.token", ""))
    except OSError: raise Bad("Android does not answer yet. Wait until it is up")
    ini = game_size(emu.ROOT / name); size = ini or size
    g = [0.0, 9.8]; hand = Hand(lambda i, u, v, on: door.send(touches([(i, *(round(a * b) for a, b in zip(panel(g, u, v), size)), 1 if on else 0)])), lambda k: door.send(button(k)))
    package = foreground(droid, name); games = store().get("games") or {}; all_ = layouts(); ids = [l["id"] for l in all_]
    first = next((i for i in (want, games.get(package), store().get("last")) if i in ids), ids[0])
    side = [None]                       # which way the phone lies for this layout
    def choose(i):
        l = next(x for x in layouts() if x["id"] == i); side[0] = l["wide"]; hand.layout(l["items"]); say(locked=False, layout=i)
        with edit() as s:
            s["last"] = i
            if package: s.setdefault("games", {})[package] = i
    choose(first); say(ready=True, package=package); pads = {}; asked = door.ask("getSensor"); buf = b""; seen = last = None; looks = tilt = 0; fitted = None; win = None
    os.set_blocking(0, False)
    try:
        while True:
            now = time.monotonic()
            if now - looks > .4:
                looks = now; win = window(pid)
                if not droid.alive(name) or not win: raise Bad("Android was closed")
                here = {p["at"]: p for p in gamepads() if p["open"]}
                for at in [a for a in pads if a not in here]: os.close(pads.pop(at).fd)
                for at, p in here.items():
                    if at not in pads:
                        with contextlib.suppress(OSError): pads[at] = Pad(p)
                hand.pads = list(pads.values()) if win["seen"] and not hand_off[0] and side[0] == fitted else []
            if now - tilt > 1 and asked is None: tilt = now; asked = door.ask("getSensor")
            if asked is not None and (a := door.answer(asked)) is not None:
                asked = None; v = next((x for f, x in fields(a) if f == 3), b""); f = b"".join(x for n, x in fields(v) if n == 1)
                if len(f) >= 8: g[:] = struct.unpack_from("<2f", f)
            elif asked in door.ended: asked = None
            lying = abs(g[0]) > abs(g[1]); shape = (size[1], size[0]) if lying else size
            if fitted != lying and win: fitted = lying; fit(win, shape); looks = now - .3; hand.lift(); hand.locked = False; say(locked=False)
            state = dict(win=win and {k: win[k] for k in ("x", "y", "w", "h", "screen", "seen")}, pads=[p.name for p in pads.values()], wide=lying)
            if state != last: last = state; hand.view = (win["w"], win["h"]); say(**state); (hand.lift() if not win["seen"] else None)
            r, _, _ = select.select([0, door.sock, *(p.fd for p in pads.values())], [], [], .008 if hand.soon() else .1)
            if door.sock in r: door.read()
            for at, p in list(pads.items()):
                if p.fd in r:
                    try: news = p.read()
                    except OSError: os.close(pads.pop(at).fd); hand.pads = list(pads.values()); hand.lift(); continue
                    for k, on in news:
                        say(pad=k, on=on)
                        if win["seen"] and not hand_off[0]:
                            if side[0] == fitted: hand.press(k, on, "pad")
                            elif on and k in REST: door.send(button(REST[k]))
            if 0 in r:
                b = os.read(0, 65536)
                if not b: return
                *lines, buf = (buf + b).split(b"\n")
                for l in lines:
                    try: o = json.loads(l)
                    except ValueError: continue
                    if "k" in o:
                        if hand.press(str(o["k"]), bool(o["d"])): say(locked=hand.locked); middle(win) if hand.locked else None
                    elif "m" in o: hand.turn(num(o["m"][0], -1, 1), num(o["m"][1], -1, 1))
                    elif "at" in o:
                        hand.move(num(o["at"][0], 0, 1), num(o["at"][1], 0, 1))
                        if "d" in o: hand.finger("mouse", *hand.mouse, bool(o["d"]))
                    elif "middle" in o: middle(win)
                    elif "t" in o: door.send(word(str(o["t"])[:200]))
                    elif "b" in o and str(o["b"]) in SENDS: door.send(button(o["b"]))
                    elif "w" in o: door.send(wheel(int(num(o["w"], -1200, 1200))))
                    elif "layout" in o and o["layout"] in {x["id"] for x in layouts()}: choose(o["layout"])
                    elif "items" in o: hand.layout(clean({"name": "now", "items": o["items"]})["items"])
                    elif "rest" in o: hand_off[0] = bool(o["rest"]); hand.lift(); hand.locked = False; say(locked=False)
                    elif "turn" in o: droid.call(name, "emu", "rotate")
            hand.tick()
    finally:
        with contextlib.suppress(OSError, Bad): hand.lift()
hand_off = [False]
SENDS = ("GoBack", "GoHome", "AppSwitch", "Enter", "Backspace", "Delete", "Tab", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight")
REST = {"A": "Enter", "B": "GoBack", "Select": "GoBack", "Start": "GoHome", "Up": "ArrowUp", "Down": "ArrowDown", "Left": "ArrowLeft", "Right": "ArrowRight"}      # no game on the screen: a gamepad walks through the menus
def middle(w): do(f"hl.dsp.cursor.move({{ x = {round(w['mx'] + w['x'] + w['w'] / 2)}, y = {round(w['my'] + w['y'] + w['h'] / 2)} }})")
def fit(w, shape):
    """as large as the screen allows, in the shape of the phone, so places on the window are places on the glass"""
    l, t, r, b = w["room"]; W, H = w["mw"] - l - r - 24, w["mh"] - t - b - 24; f = min(W / shape[0], H / shape[1]); a, h = round(shape[0] * f), round(shape[1] * f); at = f'window = "address:{w["address"]}"'
    if w["full"]: do(f'hl.dsp.window.fullscreen({{ action = "unset", {at} }})')
    if not w["floating"]: do(f'hl.dsp.window.float({{ action = "enable", {at} }})')
    do(f"hl.dsp.window.resize({{ x = {a}, y = {h}, {at} }})"); do(f'hl.dsp.window.move({{ x = {round(w["mx"] + l + 12 + (W - a) / 2)}, y = {round(w["my"] + t + 12 + (H - h) / 2)}, {at} }})')
def game_size(at):
    with contextlib.suppress(OSError, KeyError, ValueError):
        d = dict(l.split("=", 1) for l in (at / "avd/config.ini").read_text().splitlines() if "=" in l); return int(d["hw.lcd.width"]), int(d["hw.lcd.height"])
def foreground(droid, name):
    m = re.search(r"ResumedActivity.*?\s([\w.]+)/", droid.call(name, "shell", "dumpsys activity activities | grep -m1 ResumedActivity", t=4)[1]); return m[1] if m and "launcher" not in m[1] else ""


def main():
    what, *a = sys.argv[1:] or [""]
    try:
        if what == "list": r = {"layouts": layouts(), "pads": gamepads()}
        elif what == "save": r = save(json.loads(a[0]))
        elif what == "remove": r = remove(a[0])
        elif what == "play": play(a[0], a[1] if a[1:] else ""); return
        else: sys.exit(__doc__)
    except (Bad, OSError, ValueError, LookupError, AttributeError) as e: r = {"error": str(e) if isinstance(e, Bad) else f"That did not work: {e}"}
    except Exception as e:
        if type(e).__name__ != "Stop": raise
        r = {"error": str(e)}
    print(json.dumps(r), flush=True); sys.exit("error" in r)
if __name__ == "__main__": main()
