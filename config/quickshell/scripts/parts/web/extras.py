"""Commands of your own, and what runs by the clock."""
import os, time
from pathlib import Path
from . import config, projects, server, systemd, versions
from .base import HOME, MINE, put, SELF, SERVICES, Stop, UNITS

def own(n, on):
    """Any other program as a service: a command, and the folder it starts in."""
    u = f"ararya-dev-own-{n}.service"
    with config.change() as c:
        o = c["own"][n]; o["on"] = on
    if on:
        if put(UNITS / u, systemd.service(n, systemd.sd("/bin/sh", "-c", "exec " + o["cmd"]), f"WorkingDirectory={(o.get('dir') or str(HOME)).replace('%', '%%')}")): systemd.user("daemon-reload")
        systemd.user("reset-failed", u); systemd.user("start", u); time.sleep(.6)
        if not systemd.active(u): own(n, False); raise Stop(f"{n} stopped right away: " + server.why(u))
        if c["auto"]: systemd.user("enable", u)
    else: systemd.user("disable", u); systemd.user("stop", u)

def own_set(o):
    n = config.clean(o.get("name", ""))
    if not n or n in SERVICES: raise Stop("Give it a name of its own, with letters or numbers")
    if o.get("remove"):
        own(n, False)
        with config.change() as c: c["own"].pop(n, None)
        (UNITS / f"ararya-dev-own-{n}.service").unlink(missing_ok=True); systemd.user("daemon-reload"); return
    if not o.get("cmd", "").strip() or "\n" in o["cmd"]: raise Stop("What should it run?")
    if o.get("dir") and not Path(o["dir"]).expanduser().is_dir(): raise Stop("There is no such folder")
    with config.change() as c: c["own"][n] = dict(cmd=o["cmd"].strip(), dir=str(Path(o["dir"]).expanduser()) if o.get("dir") else "", on=False)

EVERY = {"minute": "*-*-* *:*:00", "5 minutes": "*-*-* *:0/5:00", "hour": "hourly", "day": "daily", "week": "weekly"}

def cron(o):
    n = config.clean(o.get("name", "")); u = f"ararya-dev-cron-{n}"
    if not n: raise Stop("Give it a name with letters or numbers")
    if o.get("remove"):
        systemd.user("disable", "--now", u + ".timer"); [(UNITS / (u + x)).unlink(missing_ok=True) for x in (".timer", ".service")]
        with config.change() as c: c["cron"].pop(n, None)
        systemd.user("daemon-reload"); return
    if o.get("every") not in EVERY or not o.get("cmd", "").strip() or "\n" in o["cmd"]: raise Stop("It needs a command and how often")
    d = Path(o.get("dir") or HOME).expanduser()
    if not d.is_dir(): raise Stop("There is no such folder")
    c = config.load(); s = projects.here(c, d); e = versions.around(s["php"], c) if s["php"] else os.environ
    put(UNITS / (u + ".service"), "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {n}", "", "[Service]", "Type=oneshot", "WorkingDirectory=" + str(d).replace("%", "%%"), "Environment=" + systemd.sd("PATH=" + e["PATH"], "PHP_INI_SCAN_DIR=" + e.get("PHP_INI_SCAN_DIR", "")), "ExecStart=" + systemd.sd("/bin/sh", "-c", o["cmd"].strip()), ""]))
    put(UNITS / (u + ".timer"), "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {n}", "", "[Timer]", f"OnCalendar={EVERY[o['every']]}", "AccuracySec=1s", "Persistent=true" if o["every"] in ("day", "week") else "", "", "[Install]", "WantedBy=timers.target", ""]))
    with config.change() as c: c["cron"][n] = dict(cmd=o["cmd"].strip(), dir=str(d), every=o["every"])
    systemd.user("daemon-reload"); systemd.user("enable", "--now", u + ".timer")

def daily(on):
    """Every database once a day, and the last seven of each are kept."""
    u = "ararya-dev-backup"
    if on:
        put(UNITS / (u + ".service"), "\n".join([MINE, "[Unit]", "Description=Ararya Dev: databases", "", "[Service]", "Type=oneshot", "ExecStart=" + systemd.sd("/usr/bin/python3", "-I", SELF, "db", "backup"), ""]))
        put(UNITS / (u + ".timer"), "\n".join([MINE, "[Unit]", "Description=Ararya Dev: databases", "", "[Timer]", "OnCalendar=daily", "Persistent=true", "", "[Install]", "WantedBy=timers.target", ""])); systemd.user("daemon-reload"); systemd.user("enable", "--now", u + ".timer")
    else: systemd.user("disable", "--now", u + ".timer")
