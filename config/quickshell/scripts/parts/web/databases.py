"""What is inside the databases."""
import contextlib, csv, io, re, sqlite3, urllib.request
from pathlib import Path
from . import backups, config, systemd
from .base import BIN, run, RUN, SERVICES, SQL, Stop

def sql(k, s, db="", raw=False, **o):
    if not systemd.active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
    code, said = run(*client(k, db), *(["-N", "-B"] if k == "mariadb" else ["-A", "-t", "-X", "-q", "-v", "ON_ERROR_STOP=1"]), *([] if raw else ["-e" if k == "mariadb" else "-c", s]), t=600 if raw else 30, **o)
    if code: raise Stop((said.splitlines() or ["It did not work"])[-1][:240])
    return said

def client(k, db=""):
    if k == "mariadb": return [BIN / "mariadb", "--no-defaults", f"--socket={RUN}/mariadb.sock", "-uroot", *([db] if db else [])]
    return [BIN / "psql", "-h", RUN, "-p", config.load()["ports"].get(k, 5432), "-U", "postgres", "-d", db or "postgres"]

def databases(k):
    if k == "mariadb": out = sql(k, "SELECT s.schema_name, COALESCE(SUM(t.data_length+t.index_length),0), COUNT(t.table_name) FROM information_schema.schemata s LEFT JOIN information_schema.tables t ON t.table_schema=s.schema_name WHERE s.schema_name NOT IN ('mysql','information_schema','performance_schema','sys') GROUP BY 1 ORDER BY 1").replace("\t", "|")
    else: out = sql(k, "SELECT datname, pg_database_size(datname), -1 FROM pg_database WHERE NOT datistemplate AND datname<>'postgres' ORDER BY 1")
    return [dict(name=a, size=int(b), tables=int(n)) for a, b, n in (l.rsplit("|", 2) for l in out.splitlines() if l.count("|") >= 2)]

def known(n):
    """One that exists may have been named by a program, with signs we would not choose"""
    if not re.fullmatch(r"[\w$][\w$ .@-]{0,62}", n or ""): raise Stop("The name of that database can not be used here")
    return n

def quote(k, n): return f"`{known(n)}`" if k == "mariadb" else f'"{known(n)}"'
def make_db(k, n, old=False): (known if old else backups.named)(n); sql(k, f"CREATE DATABASE {quote(k, n)}" + (" CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci" if k == "mariadb" else ""))

def cells(k, s, db):
    """An answer as columns and rows, for the window."""
    if k == "sqlite":
        with contextlib.closing(sqlite3.connect(f"file:{urllib.request.pathname2url(db)}?mode=rw", uri=True, timeout=5)) as x:
            cur = x.execute(s); rows = [["NULL" if v is None else f"({len(v)} bytes)" if isinstance(v, bytes) else str(v) for v in r] for r in cur.fetchmany(200)]; x.commit(); return [d[0] for d in cur.description or []], rows
    if not systemd.active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
    code, said = run(*client(k, db), *(["-B", "-e", s] if k == "mariadb" else ["-X", "-q", "--csv", "-P", "null=NULL", "-v", "ON_ERROR_STOP=1", "-c", s]), t=30)
    if code: raise Stop((said.splitlines() or ["It did not work"])[-1][:300])
    if k == "mariadb": r = [[re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t", "0": ""}.get(m[1], m[1]), x) for x in l.split("\t")] for l in said.split("\n") if l]
    else: r = list(csv.reader(io.StringIO(said)))
    return (r[0], r[1:201]) if r else ([], [])

def look(k, db, table="", ask=""):
    if k not in (*SQL, "sqlite"): raise Stop("There is no such database")
    if k != "sqlite": known(db)
    elif not Path(db).is_file(): raise Stop("The file of this database is not there")
    names = [r[0] for r in cells(k, {"mariadb": "SHOW TABLES", "postgresql": "SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY 1", "sqlite": "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY 1"}[k], db)[1]]
    if not ask:
        if not table: return dict(tables=names, columns=[], rows=[])
        if table not in names: raise Stop("There is no such table")
        b = "`" if k == "mariadb" else '"'; ask = f"SELECT * FROM {b}{table.replace(b, b * 2)}{b} LIMIT 200"
    a, r = cells(k, ask, db); return dict(tables=names, columns=a, rows=[[x[:300] for x in y] for y in r])

def drop(k, n):
    f = backups.backup(k, n)          # so a wrong click is not the end
    sql(k, f"DROP DATABASE {quote(k, n)}" + ("" if k == "mariadb" else " WITH (FORCE)")); return f

def bring(k, n, f):
    if not Path(f).is_file(): raise Stop("That file is not there")
    if n not in [d["name"] for d in databases(k)]: make_db(k, n, True)
    with open(f, "rb") as i: sql(k, "", n, raw=True, stdin=i)
