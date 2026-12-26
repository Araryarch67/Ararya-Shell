#!/usr/bin/env python3
"""Keeps the edges of every screen free for the bar and the frame. Reads the four sizes from stdin: left right top bottom.
Four windows of one pixel did this in the shell, and each of them brought an OpenGL of its own: 50 MB for nothing to see.
This speaks to the compositor itself, with one see-through pixel in ordinary memory."""
import array, os, select, socket, struct, sys
EDGES = (4, 8, 1, 2)            # left right top bottom, as the layer shell counts them


class Way:
    def __init__(s):
        at = os.environ.get("WAYLAND_DISPLAY", "wayland-0"); s.sock = socket.socket(socket.AF_UNIX)
        s.sock.connect(at if at.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], at))
        s.next = 2; s.buf = b""; s.have = {}; s.screens = {}; s.surfaces = {}; s.sizes = None; s.pixel = 0
        s.registry = s.send(1, 1, "n")
    def send(s, obj, op, kinds="", *a, fd=None):
        """n is a new object, whose number comes back"""
        out, a, new = b"", list(a), 0
        for k in kinds:
            if k == "n": new = s.next; s.next += 1; out += struct.pack("=I", new)
            elif k == "s": b = a.pop(0).encode() + b"\0"; out += struct.pack("=I", len(b)) + b + bytes(-len(b) % 4)
            else: out += struct.pack("=i" if k == "i" else "=I", a.pop(0))
        m = struct.pack("=II", obj, (8 + len(out)) << 16 | op) + out
        if fd is None: s.sock.sendall(m)
        else: s.sock.sendmsg([m], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd]))])
        return new
    def bind(s, name, what, version): return s.send(s.registry, 0, "usun", name, what, version)
    def read(s):
        b = s.sock.recv(65536)
        if not b: sys.exit(0)            # the session ended
        s.buf += b
        while len(s.buf) >= 8:
            obj, w = struct.unpack_from("=II", s.buf); size = w >> 16
            if len(s.buf) < size: break
            b = s.buf[8:size]; s.buf = s.buf[size:]; s.event(obj, w & 0xffff, b)
    def event(s, obj, op, b):
        if obj == 1 and op == 0: sys.exit("The compositor said no: " + b[12:].split(b"\0")[0].decode(errors="replace"))
        elif obj == s.registry and op == 0:
            name, n = struct.unpack_from("=II", b); what = b[8:8 + n - 1].decode()
            if what in ("wl_compositor", "wl_shm", "zwlr_layer_shell_v1"): s.have[what] = s.bind(name, what, 1)
            elif what == "wl_output": s.screens[name] = s.bind(name, what, 1); s.fill()
        elif obj == s.registry and op == 1:
            name, = struct.unpack("=I", b); s.screens.pop(name, None)
            for k in [k for k in s.surfaces if k[0] == name]: s.drop(k)
        else:
            for k, (surface, layer) in list(s.surfaces.items()):
                if obj != layer: continue
                if op == 0: s.send(layer, 6, "u", *struct.unpack_from("=I", b)); s.send(surface, 1, "uii", s.pixel, 0, 0); s.send(surface, 6)
                else: s.drop(k)
    def drop(s, k): surface, layer = s.surfaces.pop(k); s.send(layer, 7); s.send(surface, 0)
    def fill(s):
        """a zone for each edge of each screen, or its new size"""
        if len(s.have) < 3 or not s.sizes: return
        if not s.pixel:
            fd = os.memfd_create("zone"); os.ftruncate(fd, 4); pool = s.send(s.have["wl_shm"], 0, "ni", 4, fd=fd); os.close(fd)
            s.pixel = s.send(pool, 0, "niiiiu", 0, 1, 1, 4, 0); s.region = s.send(s.have["wl_compositor"], 1, "n")
        for name, screen in s.screens.items():
            for edge, size in zip(EDGES, s.sizes):
                k = (name, edge)
                if k not in s.surfaces:
                    surface = s.send(s.have["wl_compositor"], 0, "n"); layer = s.send(s.have["zwlr_layer_shell_v1"], 0, "nuuus", surface, screen, 2, "ararya-zone"); s.surfaces[k] = (surface, layer)
                    s.send(layer, 0, "uu", 1, 1); s.send(layer, 1, "u", edge); s.send(surface, 5, "u", s.region)
                surface, layer = s.surfaces[k]; s.send(layer, 2, "i", size); s.send(surface, 6)


def main():
    w = Way(); line = b""
    while True:
        r, _, _ = select.select([w.sock, 0], [], [])
        if w.sock in r: w.read()
        if w.have and len(w.have) == 3 and w.sizes and not w.surfaces: w.fill()
        if 0 in r:
            b = os.read(0, 4096)
            if not b: return
            *full, line = (line + b).split(b"\n")
            for l in full:
                try: n = [max(0, min(400, int(x))) for x in l.split()]
                except ValueError: continue
                if len(n) == 4: w.sizes = n; w.fill()
if __name__ == "__main__":
    try: main()
    except (OSError, KeyError) as e: sys.exit(str(e))
    except KeyboardInterrupt: pass
