"""Helpers of a site: Vite, queue, schedule, sharing."""
import os, re, time, tomllib
from pathlib import Path
from . import config, projects, server, systemd, versions
from .base import APPS, BIN, PROCS, run, SHARE, Stop, text

def begin(c, s, what):
    can = projects.procs(s)
    if what not in can: raise Stop({"share": "Sharing needs the package cloudflared", "vite": "This site has no \"dev\" script in package.json", "dumps": "This site has no var-dump-server. Laravel brings it with composer install", "reverb": "Install Reverb first: ararya dev artisan install:broadcasting"}.get(what, "This site can not run that"))
    if what == "vite" and not (Path(s["dir"]) / "node_modules").is_dir(): raise Stop("Its JavaScript packages are not installed yet. Run npm install in its folder")
    if what == "app" and (Path(s["dir"]) / "package.json").is_file() and not (Path(s["dir"]) / "node_modules").is_dir() and not s["cmd"]: raise Stop("Its packages are not installed yet. Run npm install in its folder")
    e = versions.around(s["php"], c) if s["php"] else dict(os.environ); e.setdefault("PHP_INI_SCAN_DIR", ""); u = systemd.unit(s["name"], what); systemd.user("stop", u)
    if s["port"]: e["PORT"] = str(s["port"])
    cmd = [*(["mise", "exec", "--"] if tools(s) and (BIN / "mise").exists() else []), *can[what]]; systemd.user("reset-failed", u)
    code, said = run("systemd-run", "--user", "--quiet", "--collect", "--unit", u, "--working-directory", s["dir"], "-p", "KillMode=mixed", "-p", "TimeoutStopSec=5", "--setenv=PHP_INI_SCAN_DIR=" + e["PHP_INI_SCAN_DIR"], "--setenv=PATH=" + e["PATH"], "--setenv=FORCE_COLOR=0", *(["-p", "RuntimeMaxSec=12h"] if what == "share" else []), *([f"--setenv=PORT={s['port']}", f"--setenv=SERVER_PORT={s['port']}"] if what == "app" else []), "--", "/usr/bin/env", *cmd)
    if code: raise Stop("It did not start: " + (said.splitlines() or ["no reason given"])[-1])
    time.sleep(.7)
    if not systemd.active(u): raise Stop(f"{PROCS[what]} stopped right away: " + ((run("journalctl", "--user", "-u", u, "-n", "3", "-o", "cat", "--no-pager")[1].splitlines() or [""])[-1])[:200])

def tools(s):
    """Versions that mise keeps for this site: {node: 22}"""
    try: return {k: str(v if not isinstance(v, (dict, list)) else (v.get("version", "") if isinstance(v, dict) else v[0])) for k, v in tomllib.loads(text(Path(s["dir"]) / "mise.toml")).get("tools", {}).items()} if s["dir"] else {}
    except (ValueError, IndexError): return {}

def shared(n):
    m = re.findall(r"https://[a-z0-9-]+\.trycloudflare\.com", run("journalctl", "--user", "-u", systemd.unit(n, "share"), "-n", "80", "-o", "cat", "--no-pager")[1])
    return m[-1] if m else ""

def helper(n, what, on):
    if what not in PROCS: raise Stop("There is: " + ", ".join(PROCS))
    with config.change() as c:
        s = projects.site(c, n); o = c["sites"].setdefault(s["name"], {})
        if what == "share" and on and not s["share"]: o["share"] = next(p for p in range(SHARE, SHARE + 400) if p not in [x.get("share") for x in c["sites"].values()])
        if what == "app" and on and not s["port"]:
            took = [x.get("port") for x in c["sites"].values()]; o["port"] = next(p for p in range(APPS, APPS + 900) if p not in took and not systemd.listens(p)); s["port"] = o["port"]
        if on and what not in projects.procs(s | {"share": o.get("share", 0)}): begin(c, s, what)         # says what is missing
        o["with"] = [x for x in o.get("with", []) if x != what] + ([what] if on else [])
        if what == "dumps": o["dumps"] = on
        s = projects.site(c, n)
    if what in ("share", "dumps") or what == "app" and on: server.apply(c, what == "app")
    if on:
        try: begin(c, s, what)
        except Stop: helper(n, what, False); raise
    else: systemd.user("stop", systemd.unit(s["name"], what))
