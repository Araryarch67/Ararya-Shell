"""On, off, and the choices of one site."""
import contextlib, re, subprocess
from pathlib import Path
from . import config, dotenv, engines, extras, helpers, projects, server, systemd, versions
from .base import LIMITS, PROCS, Stop, UNITS

def halt():
    c = config.load(); u = [p.name for p in UNITS.glob("ararya-dev-*.service")]
    systemd.user("stop", *[systemd.unit(n, w) for n in projects.found(c) for w in PROCS], *[x for x in u if not x.startswith("ararya-dev-cron-") and x != "ararya-dev-backup.service"])

def onoff(on, n=""):
    if not n:
        if not on: halt(); return
        c = config.load(); server.apply(c, True)
        for k in c.get("on", []): engines.serve(k, True)
        for s in projects.found(c).values():
            if not s["off"]:
                for w in s["wants"]:
                    if w != "share" and not systemd.active(systemd.unit(s["name"], w)):      # never open to the internet again by itself
                        with contextlib.suppress(Stop): helpers.begin(c, s, w)
        return
    with config.change() as c:
        s = projects.site(c, n); c["sites"].setdefault(s["name"], {})["off"] = not on
        if not on: c["sites"][s["name"]]["with"] = [w for w in s["wants"] if w != "share"]
    if on:
        server.apply(c, True); k = {"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(dotenv.env_read(Path(s["dir"]) / ".env").get("DB_CONNECTION", "") if s["dir"] else "")
        e = dotenv.env_read(Path(s["dir"]) / ".env") if k else {}
        if k and engines.ready(k) and str(c["ports"].get(k)) == e.get("DB_PORT") and e.get("DB_HOST") in ("127.0.0.1", "localhost"): engines.serve(k, True)
        for w in s["wants"]:
            if w != "share": helpers.begin(c, s, w)
    else: systemd.user("stop", *[systemd.unit(s["name"], w) for w in PROCS]); server.apply(c)

def option(n, k, v):
    with config.change() as c: c["sites"].setdefault(projects.site(c, n)["name"], {})[k] = v
    s = projects.site(c, n)
    # links that Laravel makes outside of a page visit come from here
    if k == "secure" and s["dir"] and re.match(rf"https?://{re.escape(s['name'])}\.localhost(:\d+)?/?$", dotenv.env_read(Path(s["dir"]) / ".env").get("APP_URL", "")): dotenv.env_write(Path(s["dir"]) / ".env", {"APP_URL": projects.url(s, projects.ports80())})
    server.apply(c)

def settings(o):
    with config.change() as c:
        for k, v in o.get("limits", {}).items():
            if k not in LIMITS or not re.fullmatch(r"\d{1,6}[MG]?|-1", str(v)): raise Stop("That is not a limit PHP knows")
            c["limits"][k] = str(v)
        for k in ("xdebug", "auto", "daily"):
            if k in o: c[k] = bool(o[k])
    if "daily" in o: extras.daily(c["daily"])
    server.apply(c)
    if "auto" in o and not o["auto"] or not systemd.active(server.WEB): server.autostart(c, [versions.default(c)] if versions.default(c) else [])

def remove(n):
    c = config.load(); s = projects.site(c, n); onoff(False, n)
    with config.change() as c:
        c["links"] = {k: v for k, v in c["links"].items() if config.clean(k) != s["name"]}; c["proxies"].pop(s["name"], None); c["sites"].pop(s["name"], None)
    if not s["linked"]: subprocess.run(["gio", "trash", s["dir"]], check=True, capture_output=True)      # linked ones only leave the list
    server.apply(c)
