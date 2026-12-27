"""A new site, a clone, WordPress, or a second branch next to the first."""
import hashlib, io, json, os, re, secrets, shutil, signal, subprocess, sys, tarfile, tempfile, urllib.request
from pathlib import Path
from . import backups, config, databases, dotenv, engines, helpers, projects, server, systemd, versions
from .base import HOME, KITS, MADE, run, SERVICES, short, SQL, Stop, text

def tell(**k): print(json.dumps(k), flush=True)

def do(words, a, cwd, e):
    tell(step=words); last = []
    p = subprocess.Popen([str(x) for x in a], cwd=cwd, env=e, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    signal.signal(signal.SIGTERM, lambda *_: (p.terminate(), sys.exit(143)))
    for l in p.stdout:
        l = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", l).rstrip()
        if l: last = (last + [l])[-6:]; tell(line=l[:300])
    if p.wait():
        bad = [l for l in last if re.search(r"error|fail|could not|require", l, re.I)]
        raise Stop(f"{words} did not work: " + (bad or last or ["no reason given"])[-1].strip()[:240])

def wordpress(p, e, db, name):
    """From wordpress.org, checked against the checksum there."""
    tell(step="Getting WordPress"); base = "https://wordpress.org/latest.tar.gz"; h = {"User-Agent": "Ararya-Shell"}
    try:
        with urllib.request.urlopen(urllib.request.Request(base, headers=h), timeout=60) as r: b = r.read(200_000_000)
        with urllib.request.urlopen(urllib.request.Request(base + ".sha1", headers=h), timeout=30) as r: s = r.read(100).decode().strip()
    except OSError: raise Stop("wordpress.org could not be reached")
    if hashlib.sha1(b).hexdigest() != s: raise Stop("The file is not what wordpress.org says it is, so it was not used")
    tmp = Path(tempfile.mkdtemp(prefix=".ararya-", dir=p.parent))
    try:
        with tarfile.open(fileobj=io.BytesIO(b)) as t: t.extractall(tmp, filter="data")
        (tmp / "wordpress").rename(p)
    finally: shutil.rmtree(tmp, ignore_errors=True)
    d = dbname(name)
    if d not in [y["name"] for y in databases.databases(db)]: tell(step="Making the database"); databases.make_db(db, d)
    c = text(p / "wp-config-sample.php")
    for a, v in (("database_name_here", d), ("username_here", "root"), ("password_here", ""), ("'localhost'", f"'127.0.0.1:{config.load()['ports'][db]}'")): c = c.replace(a, v, 1)
    c = re.sub(r"put your unique phrase here", lambda m: secrets.token_urlsafe(48), c); f = p / "wp-config.php"; f.touch(mode=0o600); f.write_text(c)

def dbname(n): d = re.sub(r"[^a-z0-9_]", "_", n); return d if d[0].isalpha() else "db_" + d

def workspace(n, branch, copy=True):
    """The same project on another branch, next to the first, with an address and a database of its own."""
    c = config.load(); s = projects.site(c, n); src = Path(s["dir"]); b = branch.strip()
    if not b or run("git", "check-ref-format", "--branch", b)[0] or b.startswith("-"): raise Stop("That is not a name for a branch")
    if not (src / ".git").exists(): raise Stop("This site is not in Git yet")
    if run("git", "-C", src, "rev-parse", "--verify", "--quiet", "HEAD")[0]: raise Stop("Commit something in this project first. The copy starts from your last commit")
    name = config.clean(f"{s['name']}-{b}"); p = src.parent / name
    if p.exists() or name in projects.found(c): raise Stop("That one is there already")
    e = versions.around(s["php"], c) if s["php"] else dict(os.environ); known = run("git", "-C", src, "rev-parse", "--verify", "--quiet", "refs/heads/" + b)[0] == 0
    do("Making the branch" if not known else "Getting the branch", ["git", "-C", src, "worktree", "add", *([] if known else ["-b", b]), str(p), *([b] if known else [])], src, e)
    if (src / ".env").is_file():
        shutil.copyfile(src / ".env", p / ".env"); os.chmod(p / ".env", 0o600); v = dotenv.env_read(p / ".env"); k = {"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(v.get("DB_CONNECTION", "")); new = {"APP_URL": projects.url(s | {"name": name}, projects.ports80())}
        if k and copy and v.get("DB_DATABASE") and systemd.active(f"ararya-dev-{k}.service"):
            tell(step="Copying the database"); d = dbname(name); f = backups.backup(k, v["DB_DATABASE"]); databases.bring(k, d, f); f.unlink(); new["DB_DATABASE"] = d
        elif v.get("DB_CONNECTION") == "sqlite" and (src / "database/database.sqlite").is_file() and not v.get("DB_DATABASE"): shutil.copyfile(src / "database/database.sqlite", p / "database/database.sqlite")
        dotenv.env_write(p / ".env", new)
    if (p / "composer.json").is_file(): do("Installing PHP packages", ["composer", "install", "--no-interaction", "--no-progress"], p, e)
    if (p / "package.json").is_file() and shutil.which("npm"): do("Installing JavaScript packages", ["npm", "install", "--no-fund", "--no-audit"], p, e)
    with config.change() as c:
        if name not in projects.found(c): c["links"][name] = str(p)
        c["sites"][name] = {a: v for a, v in c["sites"].get(s["name"], {}).items() if a in ("php", "secure", "server")}
    server.apply(config.load(), True); tell(done=True, name=name, url=projects.url(projects.site(config.load(), name), projects.ports80()))

def new(o):
    name = config.clean(o.get("name", "")); kit, db, git = o.get("kit", ""), o.get("db") or "sqlite", o.get("clone", "")
    if not name: raise Stop("Give it a name with letters or numbers")
    if kit not in KITS and kit not in MADE: raise Stop("The starter kits are: " + ", ".join(k for k in [*KITS, *MADE] if k))
    if db not in ("sqlite", *SQL): raise Stop("The databases are: sqlite, " + ", ".join(SQL))
    if git and not re.match(r"(https://|ssh://|git@[\w.-]+:)[^\s]+$", git): raise Stop("Use a Git address that starts with https:// or git@")
    c = config.load(); at = Path(o.get("folder") or c["parks"][0] if c["parks"] else HOME / "Sites").expanduser()
    if name in projects.found(c): raise Stop("There is already a site with that name")
    if (at / name).exists(): raise Stop(f"{short(at / name)} exists already")
    if not server.able(): raise Stop("Set Ararya Dev up first: a few packages are missing")
    if kit == "wordpress" and db != "mariadb": db = "mariadb"          # it speaks nothing else
    if not shutil.which("composer") and MADE.get(kit, ("", "c"))[1] not in ("", "npm"): raise Stop("Set Ararya Dev up first: composer is missing")
    k = o.get("php") if o.get("php") in versions.phps() else versions.default(c); e = versions.around(k, c) if k or MADE.get(kit, ("", ""))[1] != "npm" else dict(os.environ); at.mkdir(parents=True, exist_ok=True); p = at / name
    if db in SQL and (kit in KITS or kit == "wordpress"): tell(step=f"Starting {SERVICES[db]['name']}"); engines.serve(db, True)
    try:
        if git:
            do("Getting the project", ["git", "clone", "--progress", "--", git, name], at, e | {"GIT_TERMINAL_PROMPT": "0"})
            if (p / "composer.json").is_file(): do("Installing PHP packages", ["composer", "install", "--no-interaction", "--no-progress"], p, e)
            if (p / ".env.example").is_file() and not (p / ".env").exists(): shutil.copyfile(p / ".env.example", p / ".env"); os.chmod(p / ".env", 0o600)
        elif kit == "wordpress": wordpress(p, e, db, name)
        elif kit == "php": p.mkdir(); (p / "public").mkdir(); (p / "public/index.php").write_text("<?php\n\necho 'Hello from PHP ' . PHP_VERSION;\n")
        elif kit in MADE and MADE[kit][1] == "npm":
            a = {"vite": ["create-vite@latest", name, "--template", "react-ts", "--no-interactive"], "next": ["create-next-app@latest", name, "--yes", "--skip-install", "--disable-git"], "nuxt": ["nuxi@latest", "init", name, "--packageManager", "npm", "--no-install", "--no-gitInit", "--template", "minimal"], "astro": ["create-astro@latest", name, "--template", "minimal", "--no-install", "--no-git", "--yes"]}[kit]
            do(f"Getting {MADE[kit][0]}", ["npx", "--yes", *a], at, e | {"CI": "1", "ASTRO_TELEMETRY_DISABLED": "1", "NEXT_TELEMETRY_DISABLED": "1", "NUXT_TELEMETRY_DISABLED": "1"})
            if not p.is_dir(): raise Stop(f"{MADE[kit][0]} made nothing")
        elif kit in MADE: do(f"Getting {MADE[kit][0]}", ["composer", "create-project", MADE[kit][1], name, "--no-interaction", "--no-progress", "--prefer-dist"], at, e)
        else: do("Getting Laravel" + (f" with {kit.capitalize()}" if kit else ""), ["composer", "create-project", KITS[kit], name, "--no-interaction", "--no-progress", "--prefer-dist", *(["--stability=dev"] if kit else [])], at, e)
    except (Stop, SystemExit, KeyboardInterrupt):
        # only what this command made itself
        if p.is_dir(): shutil.rmtree(p, ignore_errors=True)
        raise
    with config.change() as c:
        if str(at) not in c["parks"]: c["links"][name] = str(p)
        x = c["sites"].setdefault(name, {})
        if k != versions.default(c): x["php"] = k
    if (p / "artisan").is_file() and (p / ".env").is_file():
        env = {"APP_NAME": o.get("name").strip(), "APP_URL": projects.url(projects.site(c, name), projects.ports80())}
        if db in SQL:
            d = dbname(name)
            if d not in [y["name"] for y in databases.databases(db)]: tell(step="Making the database"); databases.make_db(db, d)
            env |= {"DB_CONNECTION": "mariadb" if db == "mariadb" else "pgsql", "DB_HOST": "127.0.0.1", "DB_PORT": c["ports"][db], "DB_DATABASE": d, "DB_USERNAME": "root" if db == "mariadb" else "postgres", "DB_PASSWORD": ""}
        env |= {"MAIL_MAILER": "smtp", "MAIL_HOST": "127.0.0.1", "MAIL_PORT": c["ports"].get("mail", 2525), "MAIL_USERNAME": "${APP_NAME}"} if o.get("mail", True) else {}
        dotenv.env_write(p / ".env", env)
        if not dotenv.env_read(p / ".env").get("APP_KEY"): do("Making its key", ["php", "artisan", "key:generate"], p, e)
        if db == "sqlite" and dotenv.env_read(p / ".env").get("DB_CONNECTION") == "sqlite": (p / "database/database.sqlite").touch()
        do("Making the tables", ["php", "artisan", "migrate", "--force", "--no-interaction"], p, e)
        if o.get("mail", True): engines.serve("mail", True)
    if (p / "package.json").is_file() and o.get("npm", True) and shutil.which("npm"):
        do("Installing JavaScript packages", ["npm", "install", "--no-fund", "--no-audit"], p, e)
        if '"build"' in text(p / "package.json") and (p / "artisan").is_file(): do("Building the front end", ["npm", "run", "build"], p, e)
    if o.get("git") and not (p / ".git").exists():
        do("Starting Git", ["git", "init", "-q"], p, e); do("Adding the files", ["git", "add", "-A"], p, e)
        if run("git", "-C", p, "commit", "-qm", "Set up a fresh Laravel app")[0]: tell(line="Git does not know your name yet, so nothing was committed")
    tell(step="Opening the doors"); server.apply(config.load(), True)
    if projects.site(config.load(), name)["app"]: helpers.helper(name, "app", True)
    tell(done=True, name=name, url=projects.url(projects.site(config.load(), name), projects.ports80()))
