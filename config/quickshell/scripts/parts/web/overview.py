"""Everything the window shows."""
import contextlib, re, shutil
from pathlib import Path
from . import config, databases, dotenv, engines, helpers, mailbox, projects, server, systemd, versions
from .base import BIN, LIMITS, MADE, missing, NEED, PMA, SERVICES, short, SQL, Stop, text

def version(p):
    m = re.search(r"const VERSION = '([\d.]+)", text(Path(p) / "vendor/laravel/framework/src/Illuminate/Foundation/Application.php")); return m[1] if m else ""

def state():
    c = config.load(); plain = projects.ports80(); sites = projects.found(c); can = {n: projects.procs(s) for n, s in sites.items()}; units = {systemd.unit(n, w): (n, w) for n in sites for w in can[n]}
    sv = {f"ararya-dev-{k}.service": k for k in SERVICES}; on = set(systemd.active(server.WEB, *units, *sv)); have = shutil.which("pacman") is not None
    out = []
    for n, s in sites.items():
        e = dotenv.env_read(Path(s["dir"]) / ".env") if s["dir"] else {}; d = e.get("DB_CONNECTION", "")
        run_ = [w for u, (m, w) in units.items() if m == n and u in on]
        out.append(s | dict(url=projects.url(s, plain), short=short(s["dir"]) if s["dir"] else s["proxy"], version=version(s["dir"]) if s["kind"] == "Laravel" else "", start=(s["cmd"] or projects.runs(s["dir"])[1]) if s["app"] else "", tools=helpers.tools(s), branch=(re.findall(r"refs/heads/(.+)", text(Path(s["dir"]) / ".git/HEAD")) or [""])[0] if s["dir"] else "", can=list(can[n]), running=run_, shared=helpers.shared(n) if "share" in run_ else "", ready=s["kind"] != "Laravel" or (Path(s["dir"]) / "vendor").is_dir(),
            db={"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(d, d), dbname=(e.get("DB_DATABASE") if (e.get("DB_DATABASE") or "").startswith("/") else str(Path(s["dir"]) / "database/database.sqlite")) if d == "sqlite" else e.get("DB_DATABASE", ""), debug=e.get("APP_DEBUG", "")))
    serv = []
    for u, k in sv.items():
        x = SERVICES[k]; r = dict(id=k, name=x["name"], note=x["note"], port=c["ports"].get(k, x["port"]), on=u in on, have=engines.ready(k), sql=k in SQL, dbs=[], aur=" ".join(x["need"]) if x.get("aur") else "", own=False, cmd="", page={"meilisearch": f"http://127.0.0.1:{c['ports'].get(k, 7700)}", "rabbitmq": "http://127.0.0.1:15672", "minio": f"http://127.0.0.1:{c['ports'].get(k, 9000) + 1}", "mariadb": projects.url(dict(name="phpmyadmin", secure=False), plain) if PMA.is_dir() else ""}.get(k, ""))
        if r["on"] and r["sql"]:
            with contextlib.suppress(Stop, ValueError): r["dbs"] = [d | dict(used=[s["name"] for s in out if s["db"] == k and s["dbname"] == d["name"]]) for d in databases.databases(k)]
        serv.append(r)
    mine = set(systemd.active(*[f"ararya-dev-own-{n}.service" for n in c["own"]]))
    serv += [dict(id=n, name=n, note=o["cmd"], port=0, on=f"ararya-dev-own-{n}.service" in mine, have=True, sql=False, dbs=[], aur="", own=True, cmd=o["cmd"], page="") for n, o in c["own"].items()]
    lim = LIMITS | c["limits"]
    return dict(groups=[dict(name=n, **g) for n, g in c["groups"].items()], cron=[dict(name=n, **o) for n, o in c["cron"].items()], daily=c["daily"], apache=(BIN / "httpd").exists(), nginx=(BIN / "nginx").exists(), mise=(BIN / "mise").exists(), pma=PMA.is_dir(), kits=[dict(id=k, name=v[0]) for k, v in MADE.items()], on=server.WEB in on, need=missing(NEED) if have else [], plain=plain, trusted=server.trusted(), sites=sorted(out, key=lambda s: s["name"]), services=serv, parks=[dict(dir=p, short=short(p), there=Path(p).is_dir()) for p in c["parks"]], php=versions.default(c),
        phps=[dict(id=k, version=p["version"], fpm=bool(p["fpm"]), xdebug=(Path(p["dir"]) / "xdebug.so").exists()) for k, p in versions.phps().items()], limits=lim, xdebug=c["xdebug"], auto=c["auto"], legacy="8.3" not in versions.phps() and not (BIN / "php-legacy").exists(), tunnel=(BIN / "cloudflared").exists(), mails=len(list(mailbox.BOX.glob("*.eml"))) if mailbox.BOX.is_dir() else 0)

def log(n):
    """The newest entries of the Laravel log, with their traces folded away."""
    s = projects.site(config.load(), n); fs = sorted((Path(s["dir"]) / "storage/logs").glob("laravel*.log"), key=lambda f: f.stat().st_mtime)
    if not fs: return []
    with open(fs[-1], "rb") as f: f.seek(max(0, fs[-1].stat().st_size - 400000)); t = f.read().decode(errors="replace")
    out = []
    for m in re.finditer(r"^\[(\d{4}-\d\d-\d\d[T ][\d:]+)[^\]]*\] \S+?\.(\w+): (.*?)(?=^\[\d{4}-\d\d-\d\d|\Z)", t, re.M | re.S):
        a, _, b = m[3].strip().partition("\n"); a = re.sub(r' \{"(?:exception|userId)".*$', "", a); out.append(dict(time=m[1].replace("T", " "), level=m[2].lower(), text=a[:600], more=b[:4000]))
    return out[::-1][:100]
