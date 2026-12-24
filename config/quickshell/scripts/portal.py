#!/usr/bin/env -S python3 -I
"""Portal backend of Ararya Shell: choosing files, choosing an app, and giving permission.
xdg-desktop-portal calls it over D-Bus. The windows are drawn by the shell (modules/dialogs); without the shell the GTK ones open.
Ends by itself when nothing is asked for a while; D-Bus starts it again."""
import json, os, re, shutil, signal, sys, tempfile, time, xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import unquote, urlparse
from gi.repository import Gio, GioUnix, GLib, GLibUnix

NAME, PATH, GTK = "org.freedesktop.impl.portal.desktop.ararya", "/org/freedesktop/portal/desktop", "org.freedesktop.impl.portal.desktop.gtk"
arg = lambda s: "".join(f'<arg type="{t}" name="{n}" direction="{d}"/>' for n, t, d in s)
OUT = [("response", "u", "out"), ("results", "a{sv}", "out")]
HEAD = [("handle", "o", "in"), ("app_id", "s", "in"), ("parent_window", "s", "in")]
FILE = arg(HEAD + [("title", "s", "in"), ("options", "a{sv}", "in")] + OUT)
XML = f"""<node>
<interface name="org.freedesktop.impl.portal.FileChooser"><method name="OpenFile">{FILE}</method><method name="SaveFile">{FILE}</method><method name="SaveFiles">{FILE}</method></interface>
<interface name="org.freedesktop.impl.portal.AppChooser"><method name="ChooseApplication">{arg(HEAD + [("choices", "as", "in"), ("options", "a{sv}", "in")] + OUT)}</method>
<method name="UpdateChoices">{arg([("handle", "o", "in"), ("choices", "as", "in")])}</method></interface>
<interface name="org.freedesktop.impl.portal.Access"><method name="AccessDialog">{arg(HEAD + [("title", "s", "in"), ("subtitle", "s", "in"), ("body", "s", "in"), ("options", "a{sv}", "in")] + OUT)}</method></interface>
<interface name="org.freedesktop.impl.portal.Request"><method name="Close"/></interface></node>"""
NODE = Gio.DBusNodeInfo.new_for_xml(XML)
HOME = Path.home()
live, last = {}, time.monotonic()


def text(b): return bytes(b).split(b"\0")[0].decode(errors="surrogateescape") if b else ""


class Kinds:
    """File name patterns of a mime type, those of its subtypes included."""
    globs = kids = None

    @classmethod
    def load(cls):
        cls.globs, cls.kids = {}, {}
        for d in ("/usr/share/mime", HOME / ".local/share/mime"):
            try:
                for l in Path(d, "globs2").read_text().splitlines():
                    if l[:1] != "#" and l.count(":") >= 2: cls.globs.setdefault(l.split(":")[1], []).append(l.split(":")[2])
                for l in Path(d, "subclasses").read_text().splitlines(): kid, top = l.split(); cls.kids.setdefault(top, []).append(kid)
            except (OSError, ValueError): pass

    @classmethod
    def of(cls, mime):
        if cls.globs is None: cls.load()
        if mime in ("*/*", "application/octet-stream"): return ["*"]
        todo, seen, out = [m for m in cls.globs if m.startswith(mime[:-1])] if mime.endswith("/*") else [mime], set(), []
        while todo:
            m = todo.pop()
            if m in seen: continue
            seen.add(m); out += cls.globs.get(m, []); todo += cls.kids.get(m, [])
        return out


def places():
    out, seen = [], set()
    def add(name, icon, path, group=0):
        path = str(path)
        if path and path not in seen and os.path.isdir(path): seen.add(path); out.append({"name": name, "icon": icon, "path": path, "group": group})
    add("Home", "home", HOME)
    U = GLib.UserDirectory
    for name, icon, d in (("Desktop", "desktop_windows", U.DIRECTORY_DESKTOP), ("Downloads", "download", U.DIRECTORY_DOWNLOAD), ("Documents", "description", U.DIRECTORY_DOCUMENTS), ("Pictures", "image", U.DIRECTORY_PICTURES), ("Videos", "movie", U.DIRECTORY_VIDEOS), ("Music", "music_note", U.DIRECTORY_MUSIC)): add(name, icon, GLib.get_user_special_dir(d) or "")
    try:
        for l in (HOME / ".config/gtk-3.0/bookmarks").read_text().splitlines():
            uri, _, name = l.partition(" "); p = unquote(urlparse(uri).path)
            if uri.startswith("file://"): add(name or os.path.basename(p), "bookmark", p, 1)
    except OSError: pass
    try:
        for l in Path("/proc/self/mounts").read_text().splitlines():
            p = re.sub(r"\\(\d{3})", lambda m: chr(int(m[1], 8)), l.split()[1])
            if p.startswith(("/run/media/", "/media/", "/mnt/")): add(os.path.basename(p), "hard_drive", p, 2)
    except OSError: pass
    add("This computer", "computer", "/", 2)
    return out


def recent():
    try: marks = ET.parse(HOME / ".local/share/recently-used.xbel").getroot().findall("bookmark")
    except (OSError, ET.ParseError): return []
    out = []
    for m in sorted(marks, key=lambda m: m.get("modified", ""), reverse=True):
        p = unquote(urlparse(m.get("href", "")).path)
        try: s = os.stat(p)
        except (OSError, ValueError): continue
        if os.path.isfile(p): out.append([os.path.basename(p), "f", s.st_size, int(s.st_mtime), False, p])
        if len(out) == 80: break
    return out


def choices(o):
    return [{"id": i, "name": n, "options": [list(x) for x in opts], "value": v or (opts[0][0] if opts else "false")} for i, n, opts, v in o.get("choices", [])]


def app(ident):
    try: return GioUnix.DesktopAppInfo.new(ident + ".desktop").get_name() if ident else ""
    except (TypeError, AttributeError): return ""


class Ask:
    def __init__(self, conn, sender, iface, method, params, call):
        self.conn, self.iface, self.method, self.params, self.call = conn, iface, method, params, call
        self.handle, self.done, self.dir, self.reg = params[0], False, None, 0
        try: self.reg = conn.register_object(self.handle, NODE.lookup_interface("org.freedesktop.impl.portal.Request"), self.closed, None, None)
        except GLib.Error: pass
        live[self.handle] = self
        try: q = self.question()
        except Exception as e: print("portal:", e, file=sys.stderr); return self.usual()
        self.dir = Path(tempfile.mkdtemp(prefix="ararya-ask-", dir=os.environ.get("XDG_RUNTIME_DIR")))
        (self.dir / "ask.json").write_text(json.dumps(q, ensure_ascii=True))
        self.shell("ask", lambda said: self.wait() if said == "ok" else self.usual(), str(self.dir), str(os.getpid()))

    def question(self):
        p, m = self.params, self.method
        o = p[-1]
        q = {"app": app(p[1]), "appId": p[1]}
        if m == "AccessDialog":
            return q | {"kind": "access", "title": p[3], "sub": p[4], "body": p[5], "yes": o.get("grant_label") or "Allow", "no": o.get("deny_label") or "Deny", "icon": o.get("icon", ""), "choices": choices(o)}
        if m == "ChooseApplication":
            what = o.get("filename") or o.get("uri") or o.get("content_type") or ""
            return q | {"kind": "apps", "apps": list(p[3]), "last": o.get("last_choice", ""), "what": what, "link": "uri" in o and "filename" not in o}
        self.filters = o.get("filters", [])
        if o.get("current_filter") and not self.filters: self.filters = [o["current_filter"]]
        now = o.get("current_filter")
        file = text(o.get("current_file"))
        q |= {"kind": "files", "save": m == "SaveFile", "title": p[3], "yes": o.get("accept_label", "").replace("_", ""), "many": bool(o.get("multiple")), "folders": bool(o.get("directory")) or m == "SaveFiles",
              "folder": text(o.get("current_folder")) or os.path.dirname(file), "name": o.get("current_name") or os.path.basename(file), "choices": choices(o),
              "filters": [{"name": n, "globs": sorted({g for t, w in pats for g in ([w] if t == 0 else Kinds.of(w))})} for n, pats in self.filters], "filter": self.filters.index(now) if now in self.filters else 0,
              "places": places(), "recent": [] if m != "OpenFile" or o.get("directory") else recent()}
        return q

    def shell(self, what, then, *a):
        def over(p, r):
            try: ok, out, _ = p.communicate_utf8_finish(r)
            except GLib.Error: ok, out = False, ""
            then((out or "").strip() if ok and p.get_successful() else "")
        try: Gio.Subprocess.new(["timeout", "4", "qs", "ipc", "call", "dialog", what, *a], Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE).communicate_utf8_async(None, None, over)
        except GLib.Error: then("")

    def wait(self):
        if self.done: return
        self.look = time.monotonic() + 2
        GLib.timeout_add(60, self.tick)

    def tick(self):
        if self.done: return False
        f = self.dir / "answer"
        try: said = f.read_text()
        except OSError: said = ""
        if said.endswith("\n"): self.answer(json.loads(said)); return False
        if time.monotonic() > self.look:
            self.look = time.monotonic() + 3
            self.shell("asking", lambda s: None if s == "yes" or self.done or f.exists() else self.usual(), str(self.dir))
        return True

    def answer(self, a):
        if a is None: return self.finish(1, {})
        r = {}
        if a.get("choices"): r["choices"] = GLib.Variant("a(ss)", [tuple(c) for c in a["choices"]])
        if self.method == "ChooseApplication": r = {"choice": GLib.Variant("s", a["app"])}
        elif self.method != "AccessDialog":
            files = a["files"]
            if self.method == "SaveFiles": files = [self.free(files[0], text(n)) for n in self.params[-1].get("files", [])]
            r["uris"] = GLib.Variant("as", [GLib.filename_to_uri(f, None) for f in files])
            if self.filters: r["current_filter"] = GLib.Variant("(sa(us))", self.filters[a.get("filter", 0)])
            if self.method == "OpenFile": r["writable"] = GLib.Variant("b", True)
        self.finish(0, r)

    @staticmethod
    def free(folder, name):
        name = os.path.basename(name) or "file"; stem, ext = os.path.splitext(name); n = 1
        while os.path.lexists(os.path.join(folder, name)): name = f"{stem} ({n}){ext}"; n += 1
        return os.path.join(folder, name)

    def finish(self, code, results):
        if self.done: return
        self.clean(); self.call.return_value(GLib.Variant("(ua{sv})", (code, results)))

    def clean(self):
        global last
        self.done, last = True, time.monotonic()
        live.pop(self.handle, None)
        if self.reg: self.conn.unregister_object(self.reg)
        if self.dir: shutil.rmtree(self.dir, ignore_errors=True)

    def closed(self, conn, sender, path, iface, method, params, call):
        call.return_value(None)
        if self.done: return
        if self.dir: self.shell("drop", lambda s: None, str(self.dir))
        self.finish(2, {})

    def usual(self):
        """The shell is not there: let the GTK dialog do it."""
        if self.done: return
        call, raw = self.call, self.call.get_parameters()
        self.clean()
        live[self.handle] = self           # stay until it answers
        def over(c, r):
            live.pop(self.handle, None)
            try: call.return_value(c.call_finish(r))
            except GLib.Error as e: call.return_gerror(e)
        self.conn.call(GTK, PATH, self.iface, self.method, raw, None, Gio.DBusCallFlags.NONE, GLib.MAXINT32, None, over)


def called(conn, sender, path, iface, method, params, call):
    if method == "UpdateChoices": return call.return_value(None)
    Ask(conn, sender, iface, method, params.unpack(), call)


def ready(conn, name):
    for i in NODE.interfaces:
        if not i.name.endswith(".Request"): conn.register_object(PATH, i, called, None, None)


loop = GLib.MainLoop()
for s in (signal.SIGTERM, signal.SIGINT): GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, s, loop.quit)
GLib.timeout_add_seconds(20, lambda: loop.quit() if not live and time.monotonic() - last > 60 else True)
Gio.bus_own_name(Gio.BusType.SESSION, NAME, Gio.BusNameOwnerFlags.NONE, ready, None, lambda *a: loop.quit())
loop.run()
for a in list(live.values()):
    if a.dir: shutil.rmtree(a.dir, ignore_errors=True)
