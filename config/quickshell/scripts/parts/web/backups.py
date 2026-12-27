"""Copies of databases, and bringing one back."""
import re, subprocess, time
from . import databases, systemd
from .base import BIN, DATA, SERVICES, SQL, Stop

def backups():
    out, bad = [], []
    for k in SQL:
        if not systemd.active(f"ararya-dev-{k}.service"): continue
        for d in databases.databases(k):
            try: out.append(backup(k, d["name"]))
            except Stop as e: bad.append(f"{d['name']}: {e}"); continue          # the others still get theirs
            for old in sorted((DATA / "backups").glob(f"{d['name']}-????????-??????.{k}.sql"))[:-7]: old.unlink()
    if bad: raise Stop(f"{len(out)} kept, but not " + "; ".join(bad))
    return out

def kept():
    """What was saved, newest first."""
    out = []
    for f in (DATA / "backups").glob("*.sql"):
        m = re.fullmatch(r"(.+)-(\d{8}-\d{6})\.(mariadb|postgresql)\.sql", f.name)
        if m: out.append(dict(file=f.name, name=m[1], on=m[3], size=f.stat().st_size, time=int(time.mktime(time.strptime(m[2], "%Y%m%d-%H%M%S")))))
    return sorted(out, key=lambda x: -x["time"])[:200]

def undo(name):
    """Puts a backup back. What is there now is saved first, and comes back when it goes wrong."""
    x = next((x for x in kept() if x["file"] == name), None)
    if not x: raise Stop("That backup is not there any more")
    k, n = x["on"], x["name"]; now = databases.drop(k, n) if n in [d["name"] for d in databases.databases(k)] else None
    try: databases.bring(k, n, DATA / "backups" / name)
    except Stop:
        if now: databases.sql(k, f"DROP DATABASE IF EXISTS {databases.quote(k, n)}"); databases.bring(k, n, now)
        raise
    return now

def named(n):
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,62}", n or ""): raise Stop("Use letters, numbers and _ for the name of a database")
    return n

def backup(k, n):
    databases.known(n); at = DATA / "backups"; at.mkdir(parents=True, exist_ok=True, mode=0o700); f = at / f"{n}-{time.strftime('%Y%m%d-%H%M%S')}.{k}.sql"
    if not systemd.active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
    a = [BIN / "mariadb-dump", *databases.client(k)[1:], "--single-transaction", "--routines", "--triggers", n] if k == "mariadb" else [BIN / "pg_dump", *databases.client(k)[1:-2], "--no-owner", n]
    with open(f, "wb") as o: r = subprocess.run([str(x) for x in a], stdout=o, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL)
    if r.returncode: f.unlink(); raise Stop("The backup did not work: " + r.stderr.decode(errors="replace").strip()[-200:])
    return f
