"""The web server: certificates, one PHP-FPM for each version that is used, and putting changes to work."""
import contextlib, json, os, re, shutil, socket, time
from . import projects, rules, systemd, versions
from .base import BIN, DATA, MINE, put, run, RUN, SERVICES, Stop, text, UNITS

def authority():
    """A certificate authority of your own that can only vouch for names ending in .localhost: should its key ever be stolen, it is no use against real websites."""
    d = DATA / "ca"
    if (d / "root.crt").exists() and (d / "root.key").exists(): return
    d.mkdir(parents=True, exist_ok=True, mode=0o700); os.chmod(d, 0o700)
    # a file of its own: older versions of openssl add what the system's file says as well, and then the same thing is in there twice
    put(d / "root.cnf", "[req]\ndistinguished_name=who\nx509_extensions=ca\nprompt=no\n[who]\nCN=Ararya Dev\n[ca]\nsubjectKeyIdentifier=hash\nbasicConstraints=critical,CA:TRUE\nkeyUsage=critical,keyCertSign,cRLSign\nnameConstraints=critical,permitted;DNS:localhost\n")
    code, said = run("openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-days", "3650", "-subj", f"/CN=Ararya Dev on {socket.gethostname()}", "-config", d / "root.cnf", "-keyout", d / "root.key", "-out", d / "root.crt")
    if code: shutil.rmtree(d, ignore_errors=True); raise Stop("The certificate could not be made: " + said.splitlines()[-1])
    os.chmod(d / "root.key", 0o600)

WEB = "ararya-dev-web.service"
def able(): return (BIN / "caddy").exists() and any(p["fpm"] for p in versions.phps().values())
def fpm(k): return f"ararya-dev-php{k}.service"

def apply(c, start=False):
    """Writes everything the servers read, and lets them read it again when they run."""
    on = bool(systemd.active(WEB))
    if not (on or start): return
    if not able(): raise Stop("Set Ararya Dev up first: a few packages are missing")
    authority(); RUN.mkdir(mode=0o700, parents=True, exist_ok=True); used = {s["php"] for s in projects.found(c).values() if s["dir"] and s["kind"] in projects.WITH_PHP and not s["app"] and not s["off"]} | {versions.default(c)}; fresh, again = False, []
    for k in sorted(used):
        p = versions.phps()[k]
        if not p["fpm"]: raise Stop(f"PHP {k} has no FPM. Install its -fpm package")
        versions.around(k, c); d = DATA / "php" / k
        a = put(d / "fpm.conf", "\n".join(["; " + MINE[2:], "[global]", "error_log=syslog", "daemonize=no", "[www]", f"listen={RUN}/php-{k}.sock", "listen.mode=0600", "pm=ondemand", "pm.max_children=16", "pm.process_idle_timeout=60s", "clear_env=no", "catch_workers_output=yes", "decorate_workers_output=no", ""]))
        b = put(UNITS / fpm(k), systemd.service(f"PHP {k}", systemd.sd(p["fpm"], "-F", "-y", d / "fpm.conf"), f"Environment={systemd.sd('PHP_INI_SCAN_DIR=' + versions.scan(k))}"))
        stamp = put(d / "used", text(d / "conf/ararya.ini")); fresh |= b
        if a or b or stamp: again.append(fpm(k))
    back = []
    for name, app, conf, make in (("apache", "httpd", DATA / "httpd.conf", rules.apache), ("nginx", "nginx", DATA / "nginx.conf", rules.nginx)):
        u = f"ararya-dev-{name}.service"
        if not any(s["server"] == name and not s["off"] and not s["app"] for s in projects.found(c).values()): systemd.user("stop", u) if systemd.active(u) else None; continue
        if not (BIN / app).exists(): raise Stop(f"{name.capitalize()} is not installed yet")
        a = put(conf, make(c)); b = put(UNITS / u, systemd.service(name.capitalize(), systemd.sd(BIN / app, *(["-f", conf, "-D", "FOREGROUND"] if name == "apache" else ["-p", RUN, "-c", conf])), "KillSignal=SIGTERM" if name == "apache" else f"ExecStartPre={BIN / 'mkdir'} -p {RUN}/nginx"))
        fresh |= b; back.append((u, a or b))
    new = put(DATA / "Caddyfile", rules.caddyfile(c, projects.ports80()))
    fresh |= put(UNITS / WEB, systemd.service("web server", systemd.sd(BIN / "caddy", "run", "--adapter", "caddyfile", "--config", DATA / "Caddyfile"), f"ExecReload={systemd.sd(BIN / 'caddy', 'reload', '--force', '--address', f'unix/{RUN}/caddy.sock', '--adapter', 'caddyfile', '--config', DATA / 'Caddyfile')}"))
    if fresh: systemd.user("daemon-reload")
    if again: systemd.user("restart", *again)
    for u, renew in back: systemd.user("restart" if renew else "start", u)
    systemd.user("start", *map(fpm, sorted(used)))
    dead = [k for k in sorted(used) if not answers(f"{RUN}/php-{k}.sock")]
    idle = [u for u in systemd.active(*[fpm(k) for k in versions.phps() if k not in used])]
    if idle: systemd.user("stop", *idle)
    code, said = systemd.user("reload", WEB) if on and new else systemd.user("start", WEB) if not on else (0, "")
    if code or not systemd.active(WEB): raise Stop("The web server did not start: " + why(WEB))
    autostart(c, used)
    if dead: raise Stop(f"PHP {dead[0]} did not start: " + why(fpm(dead[0])))

def answers(path):
    """PHP is up when its socket takes a visitor. systemd calls it started before that."""
    for _ in range(30):
        with socket.socket(socket.AF_UNIX) as s, contextlib.suppress(OSError): s.connect(str(path)); return True
        time.sleep(.1)
    return False

def autostart(c, used=()):
    units = [WEB, *map(fpm, used), *[f"ararya-dev-{x}.service" for x in ("apache", "nginx") if systemd.active(f"ararya-dev-{x}.service")], *[f"ararya-dev-own-{x}.service" for x, o in c["own"].items() if o.get("on")], *[f"ararya-dev-{s}.service" for s in SERVICES if c["ports"].get(s) and s in c.get("on", [])]]
    if c["auto"]: systemd.user("enable", *units)
    else: systemd.user("disable", *[p.name for p in UNITS.glob("ararya-dev-*.service")])

def why(u):
    """The last thing it complained about. Caddy speaks JSON, the others plain lines."""
    bad = ""
    for x in run("journalctl", "--user", "-u", u, "-n", "20", "-o", "cat", "--no-pager")[1].splitlines():
        if x.startswith(("Failed to start", "Reload failed", u)): continue
        if x.startswith("{"):
            with contextlib.suppress(ValueError):
                d = json.loads(x)
                if d.get("level") in ("error", "fatal"): bad = d.get("error") or d.get("msg") or bad
                continue
        if re.search(r"error|fail|denied|in use|cannot|fatal", x, re.I): bad = x
    return bad[-240:] if bad else "see journalctl --user -u " + u

def trusted():
    f = DATA / "ca/root.crt"
    return f.exists() and text(DATA / "ca/trusted") == text(f)
