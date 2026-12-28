"""Databases, cache, search and mail: starting and stopping them."""
import contextlib, re, time
from pathlib import Path
from .. import confined
from . import config, databases, extras, server, systemd
from .base import BIN, DATA, PMA, put, PYTHON, run, RUN, SELF, SERVICES, short, Stop, text, UNITS

def ready(k):
    if k == "mail": return True
    return (BIN / SERVICES[k]["app"]).exists()

def mariadb():
    """the server, and the folder it belongs to. A copy of it finds everything else where it always is"""
    base = DATA / "mariadb/program"; app = confined.free(BIN / "mariadbd", base / "sbin")
    if app.parent != base / "sbin": return app, []
    usr = Path(BIN / "mariadb-install-db").resolve().parent.parent
    for n in ("bin", "share", "lib", "lib64"):
        if (usr / n).is_dir() and not (base / n).is_symlink(): (base / n).symlink_to(usr / n)
    # Ubuntu only has the new name of this one, and the setup looks for the old one
    if not (usr / "bin/my_print_defaults").exists() and (usr / "bin/mariadb-print-defaults").exists():
        old = base / "extra/my_print_defaults"; old.parent.mkdir(exist_ok=True)
        if not old.is_symlink(): old.symlink_to(usr / "bin/mariadb-print-defaults")
    return app, [f"--basedir={base}"]

def serve(k, on):
    if k in config.load()["own"]: return extras.own(k, on)
    if k not in SERVICES: raise Stop("There is: " + ", ".join(SERVICES))
    u = f"ararya-dev-{k}.service"
    if not on:
        with config.change() as c: c["on"] = [x for x in c.get("on", []) if x != k]
        systemd.user("disable", u); systemd.user("stop", u); return
    if not ready(k): raise Stop(f"{SERVICES[k]['name']} is not installed yet")
    if systemd.active(u): return
    d = DATA / k; d.mkdir(parents=True, exist_ok=True, mode=0o700); RUN.mkdir(mode=0o700, parents=True, exist_ok=True)
    with config.change() as c:
        # the usual port, or the next one when somebody else has it. Once chosen it stays, sites have it in their .env
        p = c["ports"].get(k) or next(x for x in range(SERVICES[k]["port"], SERVICES[k]["port"] + 50) if not systemd.listens(x) and x not in c["ports"].values())
        if systemd.listens(p): raise Stop(f"Port {p} is in use by another program")
        c["ports"][k] = p; c["on"] = sorted({*c.get("on", []), k})
    more = ""
    if k == "mariadb":
        app, base = mariadb()
        if not (d / "data/mysql").is_dir():
            code, said = run(BIN / "mariadb-install-db", "--no-defaults", *base, f"--datadir={d / 'data'}", "--auth-root-authentication-method=normal", "--skip-test-db", t=120)
            put(d / "setup.log", said)
            if code: raise Stop("MariaDB could not be set up: " + " ".join([l.split("[ERROR]")[-1].strip() for l in said.splitlines() if "[ERROR]" in l and "Aborting" not in l][:2] or said.splitlines()[-1:])[:300])
        cmd = systemd.sd(app, "--no-defaults", *base, f"--datadir={d / 'data'}", f"--socket={RUN}/mariadb.sock", f"--port={p}", "--bind-address=127.0.0.1", f"--pid-file={RUN}/mariadb.pid"); more = "TimeoutStopSec=60"
    elif k == "postgresql":
        v = text(d / "data/PG_VERSION").strip(); now = re.search(r"(\d+)", run(BIN / "postgres", "--version")[1])
        if v and now and v != now[1]: raise Stop(f"Your databases were made with PostgreSQL {v}, and {now[1]} is installed now. Move {short(d / 'data')} away, start again and import your backups")
        if not v:
            code, said = run(BIN / "initdb", "-D", d / "data", "-U", "postgres", "--auth=trust", "-E", "UTF8", "--locale=C.UTF-8", t=120)
            if code: raise Stop("PostgreSQL could not be set up: " + (said.splitlines() or [""])[-1][:200])
        cmd = systemd.sd(BIN / "postgres", "-D", d / "data", "-p", p, "-k", RUN, "-c", "listen_addresses=127.0.0.1", "-c", "unix_socket_permissions=0700"); more = "KillSignal=SIGINT\nTimeoutStopSec=60"
    elif k == "valkey": cmd = systemd.sd(BIN / "valkey-server", "--port", p, "--bind", "127.0.0.1", "--dir", d, "--save", "60 1", "--daemonize", "no")
    elif k == "meilisearch": cmd = systemd.sd(BIN / "meilisearch", "--http-addr", f"127.0.0.1:{p}", "--db-path", d / "data", "--dump-dir", d / "dumps", "--no-analytics"); more = f"WorkingDirectory={str(d).replace('%', '%%')}"
    elif k == "memcached": cmd = systemd.sd(BIN / "memcached", "-l", "127.0.0.1", "-p", p, "-m", "128")
    elif k == "rabbitmq":
        put(d / "rabbitmq.conf", f"listeners.tcp.1 = 127.0.0.1:{p}\nmanagement.tcp.ip = 127.0.0.1\nmanagement.tcp.port = 15672\ndistribution.listener.interface = 127.0.0.1\n"); put(d / "plugins", "[rabbitmq_management].\n")
        cmd = systemd.sd(next((x for x in (Path("/usr/lib/rabbitmq/bin/rabbitmq-server"), BIN / "rabbitmq-server") if x.exists()))); more = "\n".join(["TimeoutStartSec=90", *["Environment=" + systemd.sd(f"{a}={b}") for a, b in dict(RABBITMQ_NODENAME="ararya@localhost", RABBITMQ_MNESIA_BASE=d / "data", RABBITMQ_LOG_BASE=d / "log", RABBITMQ_CONFIG_FILE=d / "rabbitmq.conf", RABBITMQ_ENABLED_PLUGINS_FILE=d / "plugins", RABBITMQ_PID_FILE=RUN / "rabbitmq.pid", ERL_EPMD_ADDRESS="127.0.0.1", HOME=d).items()]])
    elif k == "mongodb": (d / "data").mkdir(exist_ok=True); cmd = systemd.sd(BIN / "mongod", "--dbpath", d / "data", "--port", p, "--bind_ip", "127.0.0.1", "--unixSocketPrefix", RUN)
    elif k == "typesense": (d / "data").mkdir(exist_ok=True); cmd = systemd.sd(BIN / "typesense-server", f"--data-dir={d / 'data'}", "--api-key=ararya", "--listen-address=127.0.0.1", f"--listen-port={p}")
    elif k == "minio": cmd = systemd.sd(BIN / "minio", "server", d / "data", "--address", f"127.0.0.1:{p}", "--console-address", f"127.0.0.1:{p + 1}"); more = "Environment=MINIO_ROOT_USER=ararya MINIO_ROOT_PASSWORD=ararya-dev"
    else: cmd = systemd.sd(PYTHON, "-I", SELF, "postbox", p)
    if put(UNITS / u, systemd.service(SERVICES[k]["name"], cmd, more)): systemd.user("daemon-reload")
    systemd.user("reset-failed", u); systemd.user("start", u); t = time.time()
    while time.time() - t < (60 if k == "rabbitmq" else 25):
        if systemd.listens(p): break
        if not systemd.active(u): raise Stop(f"{SERVICES[k]['name']} did not start: " + server.why(u))
        time.sleep(.2)
    else: raise Stop(f"{SERVICES[k]['name']} does not answer")
    if k == "mariadb" and PMA.is_dir():       # phpMyAdmin does not let anybody in without a password
        with contextlib.suppress(Stop): databases.sql(k, "CREATE USER IF NOT EXISTS 'dev'@'localhost' IDENTIFIED BY 'dev'; GRANT ALL PRIVILEGES ON *.* TO 'dev'@'localhost' WITH GRANT OPTION")
    if c["auto"]: systemd.user("enable", u)
