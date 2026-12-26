#!/usr/bin/env python3
"""Ararya Dev: Laravel and PHP sites on this computer, each at its own address, with databases, HTTPS and caught mail.

  ararya dev                         what runs, and your sites
  ararya dev start | stop            everything on or off
  ararya dev start | stop SITE       one site with its helpers (Vite, queue, ...)
  ararya dev new NAME [--kit react|vue|svelte|livewire|wordpress|symfony|...] [--db sqlite|mariadb|postgresql] [--git]
  ararya dev clone ADDRESS [NAME]    a site from a Git address
  ararya dev park [FOLDER]           every folder in there becomes a site;   unpark FOLDER
  ararya dev link [NAME]             this folder becomes a site;             unlink NAME
  ararya dev proxy NAME ADDRESS      NAME.localhost for a server that runs already;  unlink NAME
  ararya dev php VERSION [SITE]      the PHP version for all sites, or for one
  ararya dev secure | unsecure SITE  HTTPS
  ararya dev run | halt SITE WHAT    vite, queue, schedule, reverb, dumps, share
  ararya dev service start | stop mariadb | postgresql | valkey | memcached | meilisearch | mail | ...
  ararya dev db list | create NAME | drop NAME | backup [NAME] | kept | restore BACKUP | import NAME FILE      (--on postgresql)
  ararya dev server SITE caddy | apache | nginx       Apache reads .htaccess
  ararya dev command SITE "COMMAND"  how an app that is not PHP starts. It gets its port in $PORT
  ararya dev tool SITE node@22       another version of Node, Python, Go, Ruby, Java, Bun ... for one site (mise)
  ararya dev workspace SITE BRANCH   a second copy of a site on another Git branch, with its own database
  ararya dev group start | stop NAME sites and services that belong together
  ararya dev env SITE [KEY [VALUE]]  reads or changes .env
  ararya dev open | logs | shell SITE
  ararya dev artisan | composer | tinker ...   in the folder you are in, with the PHP version of the site
  ararya dev setup | trust | untrust | off     asks for your password: packages and ports, HTTPS certificate, undo

Everything runs as you and listens only on this computer. Settings are in ~/.config/ararya/dev.json, databases in ~/.local/share/ararya/dev."""
import asyncio, base64, contextlib, csv, email, email.policy, fcntl, hashlib, html, io, json, os, re, secrets, shutil, signal, socket, sqlite3, subprocess, sys, tarfile, tempfile, time, tomllib, urllib.request
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
FILE = CONF / "ararya/dev.json"
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "ararya/dev"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-dev"
UNITS = CONF / "systemd/user"
BIN = Path(os.environ.get("ARARYA_DEV_BIN") or "/usr/bin")
ROOTDIR = Path(os.environ.get("ARARYA_DEV_ETC") or "/etc/systemd/system")
HTTP, HTTPS, APACHE, NGINX, SHARE, APPS, DOOR = 8480, 8443, 8481, 8482, 8500, 8900, 5000
PMA = Path("/usr/share/webapps/phpMyAdmin")
NEED = ["php", "php-fpm", "php-sqlite", "php-gd", "composer", "caddy", "git", "unzip", "openssl", "nss"]
KITS = {"": "laravel/laravel", "react": "laravel/react-starter-kit", "vue": "laravel/vue-starter-kit", "svelte": "laravel/svelte-starter-kit", "livewire": "laravel/livewire-starter-kit"}
# other things that Composer or npm can start
MADE = {"symfony": ("Symfony", "symfony/skeleton"), "statamic": ("Statamic", "statamic/statamic"), "drupal": ("Drupal", "drupal/recommended-project"), "codeigniter": ("CodeIgniter", "codeigniter4/appstarter"), "cakephp": ("CakePHP", "cakephp/app"),
    "yii": ("Yii", "yiisoft/yii2-app-basic"), "slim": ("Slim", "slim/slim-skeleton"), "wordpress": ("WordPress", ""), "php": ("PHP", ""), "vite": ("Vite", "npm"), "next": ("Next.js", "npm"), "nuxt": ("Nuxt", "npm"), "astro": ("Astro", "npm")}
SERVICES = {"mariadb": dict(name="MariaDB", note="Speaks MySQL", port=3306, app="mariadbd", need=["mariadb"]),
    "postgresql": dict(name="PostgreSQL", note="", port=5432, app="postgres", need=["postgresql", "php-pgsql"]),
    "valkey": dict(name="Valkey", note="Speaks Redis: cache, queues and sessions", port=6379, app="valkey-server", need=["valkey"]),
    "meilisearch": dict(name="Meilisearch", note="Search for Laravel Scout", port=7700, app="meilisearch", need=["meilisearch"]),
    "memcached": dict(name="Memcached", note="Cache in memory", port=11211, app="memcached", need=["memcached"]),
    "rabbitmq": dict(name="RabbitMQ", note="Message queue. Log in with guest / guest", port=5672, app="rabbitmq-server", need=["rabbitmq"]),
    "mongodb": dict(name="MongoDB", note="Documents", port=27017, app="mongod", need=["mongodb-bin"], aur=True),
    "typesense": dict(name="Typesense", note="Search. The key is ararya", port=8108, app="typesense-server", need=["typesense-bin"], aur=True),
    "minio": dict(name="MinIO", note="Files like Amazon S3. Log in with ararya / ararya-dev", port=9000, app="minio", need=["minio-bin"], aur=True),
    "mail": dict(name="Mail", note="Catches every mail your sites send. Nothing leaves this computer", port=2525, app="", need=[])}
SQL = ("mariadb", "postgresql")
PROCS = {"app": "App", "vite": "Vite", "queue": "Queue", "schedule": "Schedule", "reverb": "Reverb", "dumps": "Dumps", "share": "Share"}
LIMITS = {"memory_limit": "512M", "upload_max_filesize": "128M", "max_execution_time": "60"}
MINE = "# Written by Ararya Dev. Changes here are lost"


class Stop(Exception): pass
def run(*a, t=30, **k):
    try: r = subprocess.run([str(x) for x in a], capture_output=True, text=True, errors="replace", timeout=t, **{"stdin": subprocess.DEVNULL, **k} if "input" not in k else k); return r.returncode, (r.stdout + r.stderr).strip()
    except FileNotFoundError: return 127, f"{a[0]} is not installed"
    except subprocess.TimeoutExpired: return 124, f"{Path(str(a[0])).name} did not answer in time"
def text(p, d=""):
    try: return Path(p).read_text(errors="replace")
    except OSError: return d
def put(p, s, mode=0o644):
    """Writes only what changed, in one go. Says whether it did."""
    p = Path(p)
    if text(p, None) == s: return False
    p.parent.mkdir(parents=True, exist_ok=True); t = p.with_name(p.name + ".new"); t.touch(mode=mode); os.chmod(t, mode); t.write_text(s); t.replace(p); return True
def missing(p): return run("pacman", "-T", *p)[1].split() if p else []
def user(*a, t=60): return run("systemctl", "--user", *a, t=t)
def active(*units):
    if not units: return []
    out = user("is-active", *units)[1].splitlines()
    return [u for u, s in zip(units, out) if s.strip() in ("active", "activating", "reloading")]
def listens(port):
    for fam, at in ((socket.AF_INET, "127.0.0.1"), (socket.AF_INET6, "::1")):
        with contextlib.suppress(OSError), socket.socket(fam) as s:
            s.settimeout(.3)
            if s.connect_ex((at, port)) == 0: return True
    return False
def short(p): p = Path(p); return "~/" + str(p.relative_to(HOME)) if p.is_relative_to(HOME) and p != HOME else str(p)


# ---- settings
def load():
    try: c = json.loads(FILE.read_text())
    except FileNotFoundError: c = {}
    except ValueError: raise Stop(f"{short(FILE)} can not be read. Repair it or move it away")
    return {"parks": [str(HOME / "Sites")], "links": {}, "proxies": {}, "sites": {}, "php": "", "limits": {}, "xdebug": False, "auto": False, "ports": {}, "own": {}, "groups": {}, "cron": {}, "daily": False} | c
def save(c): put(FILE, json.dumps(c, indent=1) + "\n", 0o600)
@contextlib.contextmanager
def change():
    """Two commands at once must not lose each other's changes."""
    FILE.parent.mkdir(parents=True, exist_ok=True)
    with open(FILE.parent / ".dev.lock", "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX); c = load(); yield c; save(c)
def clean(n):
    n = re.sub(r"[^a-z0-9-]+", "-", n.lower().removeprefix("www.")).strip("-")[:50]
    return n


# ---- PHP versions: the one of Arch, php-legacy, and php83 and the like from the AUR
_php = None
def phps():
    global _php
    if _php is not None: return _php
    _php = {}
    for cli, fpm in [("php", "php-fpm"), ("php-legacy", "php-fpm-legacy"), *((p.name, "php-fpm" + p.name[3:]) for p in sorted(BIN.glob("php[0-9][0-9]")))]:
        if not (BIN / cli).exists(): continue
        code, out = run(BIN / cli, "-r", 'echo json_encode([PHP_VERSION, get_loaded_extensions(), ini_get("extension_dir"), get_loaded_extensions(true)]);')
        with contextlib.suppress(ValueError, IndexError):
            v, ext, at, zend = json.loads(out[out.index("["):]); k = ".".join(v.split(".")[:2])
            _php.setdefault(k, dict(id=k, version=v, cli=str(BIN / cli), fpm=str(BIN / fpm) if (BIN / fpm).exists() else "", have=[x.lower() for x in ext + zend], dir=at))
    return _php
def default(c): return c["php"] if c["php"] in phps() else next(iter(phps()), "")
def ini(k, c):
    """Arch leaves most extensions switched off in php.ini. This adds them for the sites, without touching /etc."""
    p = phps()[k]; l = ["; " + MINE[2:]]
    for x in ("bcmath", "curl", "exif", "gd", "gettext", "iconv", "intl", "mysqli", "pdo_mysql", "pdo_sqlite", "sqlite3", "pdo_pgsql", "pgsql", "sodium", "zip", "sockets", "igbinary", "redis"):
        if x not in p["have"] and (Path(p["dir"]) / (x + ".so")).exists(): l.append("extension=" + x)
    lim = LIMITS | c["limits"]
    l += [f"{a}={b}" for a, b in lim.items()] + [f"post_max_size={lim['upload_max_filesize']}", "display_errors=On", "display_startup_errors=On", "error_reporting=E_ALL", "opcache.revalidate_freq=0"]
    if c["xdebug"] and (Path(p["dir"]) / "xdebug.so").exists():
        if "xdebug" not in p["have"]: l.append("zend_extension=xdebug")
        l += ["xdebug.mode=debug,develop", "xdebug.start_with_request=trigger", "xdebug.client_host=127.0.0.1", "xdebug.client_port=9003", "xdebug.log_level=0"]
    return "\n".join(l) + "\n" + text(CONF / "ararya/dev/php.ini")
def around(k, c):
    """The surroundings in which php, composer and npm use the version of a site."""
    if not k: raise Stop("PHP is missing. Set Ararya Dev up first")
    d = DATA / "php" / k; put(d / "conf/ararya.ini", ini(k, c)); (d / "bin").mkdir(parents=True, exist_ok=True)
    l = d / "bin/php"
    if not l.is_symlink() or os.readlink(l) != phps()[k]["cli"]: l.unlink(missing_ok=True); l.symlink_to(phps()[k]["cli"])
    return os.environ | {"PHP_INI_SCAN_DIR": f":{d / 'conf'}", "PATH": f"{d / 'bin'}:{os.environ.get('PATH', '/usr/bin')}", "COMPOSER_NO_INTERACTION": "1"}


# ---- sites
SERVERS = {"Go": r"ListenAndServe|http\.Serve\(|gin-gonic/gin|labstack/echo|gofiber/fiber|go-chi/chi|gorilla/mux", "Rust": r"(?m)^\s*(?:\[dependencies\.)?(?:axum|actix-web|rocket|warp|poem|salvo|tide|leptos|dioxus-web)\b",
    "Java": r"spring-boot-starter-web|quarkus|micronaut|javalin|ktor-server", ".NET": r"Microsoft\.NET\.Sdk\.Web",
    "Node.js": r'"(?:express|fastify|koa|hono|@hapi/hapi|@nestjs/core|polka|h3|elysia|restify|socket\.io|webpack-dev-server|react-scripts|@angular/cli|@vue/cli-service|parcel|http-server|serve|live-server|browser-sync|gatsby|@remix-run/dev|@react-router/dev|@11ty/eleventy)"\s*:'}
def webby(p, kind):
    """A program for the terminal or the desktop can be written in Go, Rust or Node.js too. Only what answers a browser is a site."""
    pack = text(p / "package.json")
    if (p / "src-tauri").is_dir() or re.search(r'"(?:electron|@tauri-apps/[a-z]+)"\s*:', pack): return False
    if kind not in SERVERS: return True
    if kind == "Go": files = [p / "go.mod", *p.glob("*.go"), *p.glob("cmd/*/*.go"), *p.glob("internal/*/*.go")][:80]
    elif kind == "Rust": files = [p / "Cargo.toml"]
    elif kind == "Java": files = [p / n for n in ("pom.xml", "build.gradle", "build.gradle.kts")]
    elif kind == ".NET": files = list(p.glob("*.csproj"))
    else: files = [p / "package.json"]
    return any(re.search(SERVERS[kind], text(f)) for f in files)
def front(p):
    """The folder a browser may see, and what kind of site it is."""
    p = Path(p)
    if (p / "artisan").is_file() and (p / "public").is_dir(): return p / "public", "Laravel"
    if (p / "wp-login.php").is_file() or (p / "wp-config.php").is_file(): return p, "WordPress"
    if (p / "bin/console").is_file() and (p / "public/index.php").is_file(): return p / "public", "Symfony"
    for d in ("public", "webroot", "web", "."):
        if (p / d / "index.php").is_file(): return (p / d).resolve(), "PHP"
    if (k := runs(p)[0]) and webby(p, k): return p, k
    for d in ("public", "dist", "build", "."):
        if (p / d / "index.html").is_file(): return (p / d).resolve(), "Static"
    return None, ""
def runs(p):
    """What an app that brings its own server is made with, and how it starts. {port} is filled in."""
    p = Path(p); py = next((str(p / d / "bin/python") for d in (".venv", "venv") if (p / d / "bin/python").exists()), "python3")
    if (p / "package.json").is_file():
        try: j = json.loads((p / "package.json").read_text())
        except (OSError, ValueError): j = {}
        j = j if isinstance(j, dict) else {}; sc = j.get("scripts") or {}; deps = {**(j.get("dependencies") or {}), **(j.get("devDependencies") or {})}; w = "dev" if "dev" in sc else "start" if "start" in sc else ""
        tool = "bun" if (p / "bun.lock").exists() or (p / "bun.lockb").exists() else "pnpm" if (p / "pnpm-lock.yaml").exists() else "yarn" if (p / "yarn.lock").exists() else "npm"
        name, takes = next(((n, True) for d, n in (("next", "Next.js"), ("nuxt", "Nuxt"), ("astro", "Astro"), ("@sveltejs/kit", "SvelteKit"), ("vite", "Vite")) if d in deps), ("Node.js", False))
        if w: return name, f"{tool} run {w}" + ((" -- " if tool == "npm" else " ") + "--port {port}" if takes else "")
    if (p / "manage.py").is_file(): return "Django", f"{py} manage.py runserver 127.0.0.1:{{port}}"
    if (p / "bin/rails").is_file(): return "Rails", "bin/rails server -b 127.0.0.1 -p {port}"
    if (p / "deno.json").is_file() or (p / "deno.jsonc").is_file(): return "Deno", "deno task dev"
    if (p / "go.mod").is_file(): return "Go", "go run ."
    if (p / "Cargo.toml").is_file(): return "Rust", "cargo run"
    if (p / "mvnw").is_file(): return "Java", "./mvnw spring-boot:run"
    if (p / "gradlew").is_file() and not (p / "settings.gradle").is_file(): return "Java", "./gradlew bootRun"
    if any(p.glob("*.csproj")): return ".NET", "dotnet run --urls http://127.0.0.1:{port}"
    for f in ("main.py", "app.py"):
        t = text(p / f)
        if "FastAPI(" in t: return "FastAPI", f"{py} -m uvicorn {f[:-3]}:app --reload --port {{port}}"
        if "Flask(" in t: return "Flask", f"{py} -m flask --app {f[:-3]} run --debug --port {{port}}"
    return "", ""
WITH_PHP = ("Laravel", "WordPress", "Symfony", "PHP")
def env_read(f):
    out = {}
    for l in text(f).splitlines():
        m = re.match(r"\s*(?:export\s+)?([A-Za-z_]\w*)\s*=\s*(.*)$", l)
        if m:
            v = m[2].strip()
            if v[:1] in "\"'" and v[:1] and v.find(v[0], 1) > 0: v = v[1:v.find(v[0], 1)]
            else: v = re.sub(r"\s+#.*$", "", v)
            out[m[1]] = v
    return out
def env_write(f, new):
    """Changes these keys where they are, also when Laravel left them as a comment. The rest stays as it is."""
    lines = text(f).splitlines(); left = dict(new)
    def line(k, v): v = str(v); return f"{k}=" + (json.dumps(v, ensure_ascii=False) if re.search(r"[\s#\"'\\]", v) else v)
    for tries in (r"\s*(?:export\s+)?({})\s*=", r"\s*#\s*({})\s*="):
        for i, l in enumerate(lines):
            for k in list(left):
                if re.match(tries.format(re.escape(k)), l): lines[i] = line(k, left.pop(k))
    lines += [line(k, v) for k, v in left.items()]
    mode = Path(f).stat().st_mode & 0o777 if Path(f).exists() else 0o600
    put(f, "\n".join(lines) + "\n", mode)
def found(c):
    out = {}
    def add(name, p, linked):
        name = clean(name); root, kind = front(p)
        if name and name not in out and (root or linked): out[name] = dict(name=name, dir=str(p), root=str(root or p), kind=kind or "Static", linked=linked, proxy="")
    for n, p in c["links"].items():
        if Path(p).is_dir(): add(n, Path(p), True)
    for n, u in c["proxies"].items():
        if n not in out: out[n] = dict(name=n, dir="", root="", kind="Proxy", linked=True, proxy=u)
    for d in c["parks"]:
        with contextlib.suppress(OSError):
            for p in sorted(Path(d).iterdir()):
                if p.is_dir() and not p.name.startswith("."): add(p.name, p, False)
    for n, s in out.items():
        o = c["sites"].get(n, {}); s |= dict(php=o["php"] if o.get("php") in phps() else default(c), own=o.get("php") in phps(), secure=bool(o.get("secure")), off=bool(o.get("off")), wants=o.get("with", []), share=o.get("share", 0), dumps=bool(o.get("dumps")), server=o.get("server") or "caddy", cmd=o.get("cmd", ""), port=o.get("port", 0), app=bool(o.get("cmd")) or s["kind"] not in (*WITH_PHP, "Static", "Proxy"))
    return out
def site(c, n):
    s = found(c).get(clean(n))
    if not s: raise Stop(f"There is no site called {n}")
    return s
def unit(n, what): return f"ararya-dev-run-{n}.{what}.service"
def ports80(): return run("systemctl", "is-active", "ararya-dev-http.socket")[1].strip() == "active"
def url(s, plain):
    a, b = ("https", "" if plain else f":{HTTPS}") if s["secure"] else ("http", "" if plain else f":{HTTP}")
    return f"{a}://{s['name']}.localhost{b}"
def procs(s):
    """What this site can run next to PHP."""
    p = Path(s["dir"]); out = {}
    if not s["dir"]: return out
    if s["app"]: out["app"] = ["sh", "-c", "exec " + (s["cmd"] or runs(p)[1]).replace("{port}", str(s["port"]))]
    with contextlib.suppress(OSError, ValueError, AttributeError):
        if not s["app"] and "dev" in json.loads((p / "package.json").read_text()).get("scripts", {}): out["vite"] = ["npm", "run", "dev"]
    if s["kind"] == "Laravel":
        out |= {"queue": ["php", "artisan", "queue:listen", "--tries=1", "--timeout=0"], "schedule": ["php", "artisan", "schedule:work"]}
        if '"laravel/reverb"' in text(p / "composer.json"): out["reverb"] = ["php", "artisan", "reverb:start"]
    if (p / "vendor/bin/var-dump-server").exists(): out["dumps"] = ["php", "vendor/bin/var-dump-server", "--host=127.0.0.1:9912"]
    if (BIN / "cloudflared").exists(): out["share"] = ["cloudflared", "tunnel", "--no-autoupdate", "--url", f"http://127.0.0.1:{s['share'] or SHARE}"]
    return out


# ---- the web server: Caddy, and one PHP-FPM for each version that is used
def q(s): return json.dumps(str(s), ensure_ascii=False)
def caddyfile(c, plain):
    ca = DATA / "ca"
    out = [MINE, "{", f"\tadmin unix/{RUN}/caddy.sock", f"\thttp_port {HTTP}", f"\thttps_port {HTTPS}", "\tdefault_bind 127.0.0.1 [::1]", f"\tstorage file_system {q(DATA / 'caddy')}", "\tskip_install_trust", "\tauto_https disable_redirects",
        "\tservers {", "\t\tprotocols h1 h2", "\t}", "\tlog {", "\t\tlevel WARN", "\t}"]
    if (ca / "root.crt").exists(): out += ["\tpki {", "\t\tca local {", "\t\t\tname \"Ararya Dev\"", "\t\t\troot {", f"\t\t\t\tcert {q(ca / 'root.crt')}", f"\t\t\t\tkey {q(ca / 'root.key')}", "\t\t\t}", "\t\t}", "\t}"]
    out += ["}", "", "(hidden) {", "\t@hidden {", "\t\tpath_regexp (^|/)\\.|/(composer\\.(json|lock)|artisan)$", "\t\tnot path /.well-known/*", "\t}", "\terror @hidden 404", "}", "",
        # what the whole internet must never see, when a site is shared: copies of databases and settings, logs, keys, and code of others
        "(closed) {", "\t@closed path_regexp (?i)\\.(sql|sqlite3?|db|bak|old|orig|swp|log|pem|key|env|ya?ml|ini|sh)(\\.(gz|zip|bz2|xz))?$|/(vendor|node_modules)/.*\\.php$|/storage/(logs|framework)/|/(package(-lock)?|composer)\\.json$|/wp-config[^/]*$|~$", "\terror @closed 404", "}", ""]
    def body(s, extra=()):
        if s["proxy"]: return [f"\treverse_proxy {s['proxy']}"]
        mine = CONF / "ararya/dev/caddy" / (s["name"] + ".caddy"); own = [f"\timport {q(mine)}"] if mine.is_file() else []
        if s["app"]: return own + [f"\treverse_proxy 127.0.0.1:{s['port'] or 1}", "\thandle_errors 502 {", f"\t\trespond \"{s['name']} is not running. Start it in Ararya Dev.\" 502", "\t}"]
        if s["server"] != "caddy": return own + ["\timport hidden"] + (["\timport closed"] if extra else []) + [f"\treverse_proxy 127.0.0.1:{s['share'] + DOOR if extra else APACHE if s['server'] == 'apache' else NGINX}" + (" {" if extra else "")] + (["\t\theader_up X-Forwarded-Proto https", "\t}"] if extra else [])
        o = own + ["\timport hidden", *(["\timport closed"] if extra else []), f"\troot * {q(s['root'])}", "\tencode zstd gzip"]
        if s["kind"] != "Static":
            e = list(extra) + (["VAR_DUMPER_FORMAT server", "VAR_DUMPER_SERVER 127.0.0.1:9912"] if s["dumps"] else [])
            o += [f"\tphp_fastcgi unix/{RUN}/php-{s['php']}.sock" + (" {" if e else "")] + ["\t\tenv " + x for x in e] + (["\t}"] if e else [])
        return o + ["\tfile_server"]
    for s in found(c).values():
        if s["off"]: continue
        n = s["name"] + ".localhost"
        if s["secure"]:
            out += [f"http://{n}, http://*.{n} {{", f"\tredir https://{{host}}{'' if plain else f':{HTTPS}'}{{uri}} 307", "}", f"https://{n}, https://*.{n} {{", "\ttls internal", *body(s), "}", ""]
        else: out += [f"http://{n}, http://*.{n} {{", *body(s), "}", ""]
        # what a tunnel reaches: any name, and PHP is told that the outside is HTTPS
        if s["share"] and "share" in s["wants"]: out += [f"http://:{s['share']} {{", *body(s, ["HTTPS on"]), "}", ""]
    if PMA.is_dir() and default(c): out += ["http://phpmyadmin.localhost {", f"\troot * {PMA}", f"\tphp_fastcgi unix/{RUN}/php-{default(c)}.sock {{", f"\t\tenv PHP_VALUE \"mysqli.default_socket={RUN}/mariadb.sock\"", "\t}", "\tfile_server", "}", ""]
    out += ["http:// {", "\trespond \"There is no site at {host}, or it is stopped. Your sites are in Ararya Dev.\" 404", "}", ""]
    return "\n".join(out)
def apache(c):
    """For sites that rely on .htaccess. Caddy stays in front, with the names and HTTPS."""
    mods = Path("/usr/lib/httpd/modules"); l = [MINE, 'ServerRoot "/etc/httpd"', f"Listen 127.0.0.1:{APACHE}", f'PidFile "{RUN}/httpd.pid"', f'DefaultRuntimeDir "{RUN}"', f'ErrorLog "{DATA}/apache.log"', "LogLevel warn", "ServerName localhost", "TypesConfig /etc/httpd/conf/mime.types", "EnableSendfile on"]
    for m in ("mpm_event", "unixd", "authn_core", "authn_file", "authz_core", "authz_host", "authz_user", "auth_basic", "access_compat", "dir", "autoindex", "mime", "rewrite", "headers", "expires", "filter", "deflate", "alias", "env", "setenvif", "proxy", "proxy_fcgi", "negotiation"):
        if (mods / f"mod_{m}.so").exists(): l.append(f"LoadModule {m}_module {mods}/mod_{m}.so")
    l += ["SetEnvIf X-Forwarded-Proto https HTTPS=on", "DirectoryIndex index.php index.html", '<Directory "/">', "Require all denied", "</Directory>", '<FilesMatch "^\\.(ht|env|git)">', "Require all denied", "</FilesMatch>", '<LocationMatch "/\\.(?!well-known/)">', "Require all denied", "</LocationMatch>",
        f"<VirtualHost 127.0.0.1:{APACHE}>", "ServerName nothing.invalid", '<Location "/">', "Require all denied", "</Location>", "</VirtualHost>"]          # an unknown name must not end up at the first site
    for s in found(c).values():
        if s["server"] != "apache" or s["off"] or s["app"] or s["proxy"]: continue
        n = s["name"] + ".localhost"; r = str(s["root"]).replace('"', '\\"')
        away = s["share"] + DOOR if s["share"] and "share" in s["wants"] else 0          # a tunnel comes under another name, so it has a door of its own
        l += [*([f"Listen 127.0.0.1:{away}"] if away else []), f"<VirtualHost 127.0.0.1:{APACHE}{f' 127.0.0.1:{away}' if away else ''}>", f"ServerName {n}", f"ServerAlias *.{n}", f'DocumentRoot "{r}"', f'<Directory "{r}">', "Options FollowSymLinks", "AllowOverride All", "Require all granted", "</Directory>", '<FilesMatch "\\.php$">', f'SetHandler "proxy:unix:{RUN}/php-{s["php"]}.sock|fcgi://localhost"', "</FilesMatch>", "</VirtualHost>"]
    return "\n".join(l) + "\n"
def nginx(c):
    t = RUN / "nginx"; l = [MINE, f"pid {RUN}/nginx.pid;", "error_log stderr warn;", "daemon off;", "events {}", "http {", "include /etc/nginx/mime.types;", "default_type application/octet-stream;", "access_log off;", "types_hash_max_size 4096;", "server_names_hash_bucket_size 128;", f"client_max_body_size {(LIMITS | c['limits'])['upload_max_filesize'].replace('-1', '0')};",
        *[f"{k}_temp_path {t}/{k};" for k in ("client_body", "proxy", "fastcgi", "uwsgi", "scgi")], 'map $http_x_forwarded_proto $ararya_https { https on; default ""; }', f"server {{ listen 127.0.0.1:{NGINX} default_server; return 404; }}"]
    for s in found(c).values():
        if s["server"] != "nginx" or s["off"] or s["app"] or s["proxy"]: continue
        n = s["name"] + ".localhost"; own = CONF / "ararya/dev/nginx" / (s["name"] + ".conf")
        l += ["server {", f"listen 127.0.0.1:{NGINX};", *([f"listen 127.0.0.1:{s['share'] + DOOR} default_server;"] if s["share"] and "share" in s["wants"] else []), f"server_name {n} *.{n};", f"root {q(s['root'])};", "index index.php index.html;", *([f"include {q(own)};"] if own.is_file() else []), "location / { try_files $uri $uri/ /index.php?$query_string; }", "location ~ /\\.(?!well-known) { return 404; }",
            f"location ~ \\.php$ {{ try_files $uri =404; include /etc/nginx/fastcgi_params; fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name; fastcgi_param HTTPS $ararya_https if_not_empty; fastcgi_pass unix:{RUN}/php-{s['php']}.sock; }}", "}"]
    return "\n".join(l) + "\n}\n"
def service(words, start, more="", want=True):
    return "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {words}", "", "[Service]", f"ExecStart={start}", "RuntimeDirectory=ararya-dev", "RuntimeDirectoryMode=0700", "RuntimeDirectoryPreserve=yes", "Restart=on-failure", "RestartSec=2", *([more] if more else []), "", "[Install]", "WantedBy=default.target", ""])
def sd(*a): return " ".join('"' + str(x).replace("%", "%%").replace("\\", "\\\\").replace('"', '\\"').replace("$", "$$") + '"' for x in a)
def authority():
    """A certificate authority of your own that can only vouch for names ending in .localhost: should its key ever be stolen, it is no use against real websites."""
    d = DATA / "ca"
    if (d / "root.crt").exists() and (d / "root.key").exists(): return
    d.mkdir(parents=True, exist_ok=True, mode=0o700); os.chmod(d, 0o700)
    code, said = run("openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-noenc", "-days", "3650", "-subj", f"/CN=Ararya Dev on {socket.gethostname()}", "-keyout", d / "root.key", "-out", d / "root.crt",
        "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=critical,keyCertSign,cRLSign", "-addext", "nameConstraints=critical,permitted;DNS:localhost")
    if code: shutil.rmtree(d, ignore_errors=True); raise Stop("The certificate could not be made: " + said.splitlines()[-1])
    os.chmod(d / "root.key", 0o600)
WEB = "ararya-dev-web.service"
def able(): return (BIN / "caddy").exists() and any(p["fpm"] for p in phps().values())
def fpm(k): return f"ararya-dev-php{k}.service"
def apply(c, start=False):
    """Writes everything the servers read, and lets them read it again when they run."""
    on = bool(active(WEB))
    if not (on or start): return
    if not able(): raise Stop("Set Ararya Dev up first: a few packages are missing")
    authority(); RUN.mkdir(mode=0o700, parents=True, exist_ok=True); used = {s["php"] for s in found(c).values() if s["dir"] and s["kind"] in WITH_PHP and not s["app"] and not s["off"]} | {default(c)}; fresh, again = False, []
    for k in sorted(used):
        p = phps()[k]
        if not p["fpm"]: raise Stop(f"PHP {k} has no FPM. Install its -fpm package")
        around(k, c); d = DATA / "php" / k
        a = put(d / "fpm.conf", "\n".join(["; " + MINE[2:], "[global]", "error_log=syslog", "daemonize=no", "[www]", f"listen={RUN}/php-{k}.sock", "listen.mode=0600", "pm=ondemand", "pm.max_children=16", "pm.process_idle_timeout=60s", "clear_env=no", "catch_workers_output=yes", "decorate_workers_output=no", ""]))
        b = put(UNITS / fpm(k), service(f"PHP {k}", sd(p["fpm"], "-F", "-y", d / "fpm.conf"), f"Environment={sd('PHP_INI_SCAN_DIR=:' + str(d / 'conf'))}"))
        stamp = put(d / "used", text(d / "conf/ararya.ini")); fresh |= b
        if a or b or stamp: again.append(fpm(k))
    back = []
    for name, app, conf, make in (("apache", "httpd", DATA / "httpd.conf", apache), ("nginx", "nginx", DATA / "nginx.conf", nginx)):
        u = f"ararya-dev-{name}.service"
        if not any(s["server"] == name and not s["off"] and not s["app"] for s in found(c).values()): user("stop", u) if active(u) else None; continue
        if not (BIN / app).exists(): raise Stop(f"{name.capitalize()} is not installed yet")
        a = put(conf, make(c)); b = put(UNITS / u, service(name.capitalize(), sd(BIN / app, *(["-f", conf, "-D", "FOREGROUND"] if name == "apache" else ["-p", RUN, "-c", conf])), "KillSignal=SIGTERM" if name == "apache" else f"ExecStartPre=/usr/bin/mkdir -p {RUN}/nginx"))
        fresh |= b; back.append((u, a or b))
    new = put(DATA / "Caddyfile", caddyfile(c, ports80()))
    fresh |= put(UNITS / WEB, service("web server", sd(BIN / "caddy", "run", "--adapter", "caddyfile", "--config", DATA / "Caddyfile"), f"ExecReload={sd(BIN / 'caddy', 'reload', '--force', '--address', f'unix/{RUN}/caddy.sock', '--adapter', 'caddyfile', '--config', DATA / 'Caddyfile')}"))
    if fresh: user("daemon-reload")
    if again: user("restart", *again)
    for u, renew in back: user("restart" if renew else "start", u)
    user("start", *map(fpm, sorted(used)))
    dead = [k for k in sorted(used) if not answers(f"{RUN}/php-{k}.sock")]
    idle = [u for u in active(*[fpm(k) for k in phps() if k not in used])]
    if idle: user("stop", *idle)
    code, said = user("reload", WEB) if on and new else user("start", WEB) if not on else (0, "")
    if code or not active(WEB): raise Stop("The web server did not start: " + why(WEB))
    autostart(c, used)
    if dead: raise Stop(f"PHP {dead[0]} did not start: " + why(fpm(dead[0])))
def answers(path):
    """PHP is up when its socket takes a visitor. systemd calls it started before that."""
    for _ in range(30):
        with socket.socket(socket.AF_UNIX) as s, contextlib.suppress(OSError): s.connect(str(path)); return True
        time.sleep(.1)
    return False
def autostart(c, used=()):
    units = [WEB, *map(fpm, used), *[f"ararya-dev-{x}.service" for x in ("apache", "nginx") if active(f"ararya-dev-{x}.service")], *[f"ararya-dev-own-{x}.service" for x, o in c["own"].items() if o.get("on")], *[f"ararya-dev-{s}.service" for s in SERVICES if c["ports"].get(s) and s in c.get("on", [])]]
    if c["auto"]: user("enable", *units)
    else: user("disable", *[p.name for p in UNITS.glob("ararya-dev-*.service")])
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


# ---- helpers of a site: Vite, queue, schedule, ...
def begin(c, s, what):
    can = procs(s)
    if what not in can: raise Stop({"share": "Sharing needs the package cloudflared", "vite": "This site has no \"dev\" script in package.json", "dumps": "This site has no var-dump-server. Laravel brings it with composer install", "reverb": "Install Reverb first: ararya dev artisan install:broadcasting"}.get(what, "This site can not run that"))
    if what == "vite" and not (Path(s["dir"]) / "node_modules").is_dir(): raise Stop("Its JavaScript packages are not installed yet. Run npm install in its folder")
    if what == "app" and (Path(s["dir"]) / "package.json").is_file() and not (Path(s["dir"]) / "node_modules").is_dir() and not s["cmd"]: raise Stop("Its packages are not installed yet. Run npm install in its folder")
    e = around(s["php"], c) if s["php"] else dict(os.environ); e.setdefault("PHP_INI_SCAN_DIR", ""); u = unit(s["name"], what); user("stop", u)
    if s["port"]: e["PORT"] = str(s["port"])
    cmd = [*(["mise", "exec", "--"] if tools(s) and (BIN / "mise").exists() else []), *can[what]]; user("reset-failed", u)
    code, said = run("systemd-run", "--user", "--quiet", "--collect", "--unit", u, "--working-directory", s["dir"], "-p", "KillMode=mixed", "-p", "TimeoutStopSec=5", "--setenv=PHP_INI_SCAN_DIR=" + e["PHP_INI_SCAN_DIR"], "--setenv=PATH=" + e["PATH"], "--setenv=FORCE_COLOR=0", *(["-p", "RuntimeMaxSec=12h"] if what == "share" else []), *([f"--setenv=PORT={s['port']}", f"--setenv=SERVER_PORT={s['port']}"] if what == "app" else []), "--", "/usr/bin/env", *cmd)
    if code: raise Stop("It did not start: " + (said.splitlines() or ["no reason given"])[-1])
    time.sleep(.7)
    if not active(u): raise Stop(f"{PROCS[what]} stopped right away: " + ((run("journalctl", "--user", "-u", u, "-n", "3", "-o", "cat", "--no-pager")[1].splitlines() or [""])[-1])[:200])
def tools(s):
    """Versions that mise keeps for this site: {node: 22}"""
    try: return {k: str(v if not isinstance(v, (dict, list)) else (v.get("version", "") if isinstance(v, dict) else v[0])) for k, v in tomllib.loads(text(Path(s["dir"]) / "mise.toml")).get("tools", {}).items()} if s["dir"] else {}
    except (ValueError, IndexError): return {}
def shared(n):
    m = re.findall(r"https://[a-z0-9-]+\.trycloudflare\.com", run("journalctl", "--user", "-u", unit(n, "share"), "-n", "80", "-o", "cat", "--no-pager")[1])
    return m[-1] if m else ""
def helper(n, what, on):
    if what not in PROCS: raise Stop("There is: " + ", ".join(PROCS))
    with change() as c:
        s = site(c, n); o = c["sites"].setdefault(s["name"], {})
        if what == "share" and on and not s["share"]: o["share"] = next(p for p in range(SHARE, SHARE + 400) if p not in [x.get("share") for x in c["sites"].values()])
        if what == "app" and on and not s["port"]:
            took = [x.get("port") for x in c["sites"].values()]; o["port"] = next(p for p in range(APPS, APPS + 900) if p not in took and not listens(p)); s["port"] = o["port"]
        if on and what not in procs(s | {"share": o.get("share", 0)}): begin(c, s, what)         # says what is missing
        o["with"] = [x for x in o.get("with", []) if x != what] + ([what] if on else [])
        if what == "dumps": o["dumps"] = on
        s = site(c, n)
    if what in ("share", "dumps") or what == "app" and on: apply(c, what == "app")
    if on:
        try: begin(c, s, what)
        except Stop: helper(n, what, False); raise
    else: user("stop", unit(s["name"], what))


# ---- databases and the like
def ready(k):
    if k == "mail": return True
    return (BIN / SERVICES[k]["app"]).exists()
def serve(k, on):
    if k in load()["own"]: return own(k, on)
    if k not in SERVICES: raise Stop("There is: " + ", ".join(SERVICES))
    u = f"ararya-dev-{k}.service"
    if not on:
        with change() as c: c["on"] = [x for x in c.get("on", []) if x != k]
        user("disable", u); user("stop", u); return
    if not ready(k): raise Stop(f"{SERVICES[k]['name']} is not installed yet")
    if active(u): return
    d = DATA / k; d.mkdir(parents=True, exist_ok=True, mode=0o700); RUN.mkdir(mode=0o700, parents=True, exist_ok=True)
    with change() as c:
        # the usual port, or the next one when somebody else has it. Once chosen it stays, sites have it in their .env
        p = c["ports"].get(k) or next(x for x in range(SERVICES[k]["port"], SERVICES[k]["port"] + 50) if not listens(x) and x not in c["ports"].values())
        if listens(p): raise Stop(f"Port {p} is in use by another program")
        c["ports"][k] = p; c["on"] = sorted({*c.get("on", []), k})
    more = ""
    if k == "mariadb":
        if not (d / "data/mysql").is_dir():
            code, said = run(BIN / "mariadb-install-db", "--no-defaults", f"--datadir={d / 'data'}", "--auth-root-authentication-method=normal", "--skip-test-db", t=120)
            if code: raise Stop("MariaDB could not be set up: " + (said.splitlines() or [""])[-1][:200])
        cmd = sd(BIN / "mariadbd", "--no-defaults", f"--datadir={d / 'data'}", f"--socket={RUN}/mariadb.sock", f"--port={p}", "--bind-address=127.0.0.1", f"--pid-file={RUN}/mariadb.pid"); more = "TimeoutStopSec=60"
    elif k == "postgresql":
        v = text(d / "data/PG_VERSION").strip(); now = re.search(r"(\d+)", run(BIN / "postgres", "--version")[1])
        if v and now and v != now[1]: raise Stop(f"Your databases were made with PostgreSQL {v}, and {now[1]} is installed now. Move {short(d / 'data')} away, start again and import your backups")
        if not v:
            code, said = run(BIN / "initdb", "-D", d / "data", "-U", "postgres", "--auth=trust", "-E", "UTF8", "--locale=C.UTF-8", t=120)
            if code: raise Stop("PostgreSQL could not be set up: " + (said.splitlines() or [""])[-1][:200])
        cmd = sd(BIN / "postgres", "-D", d / "data", "-p", p, "-k", RUN, "-c", "listen_addresses=127.0.0.1", "-c", "unix_socket_permissions=0700"); more = "KillSignal=SIGINT\nTimeoutStopSec=60"
    elif k == "valkey": cmd = sd(BIN / "valkey-server", "--port", p, "--bind", "127.0.0.1", "--dir", d, "--save", "60 1", "--daemonize", "no")
    elif k == "meilisearch": cmd = sd(BIN / "meilisearch", "--http-addr", f"127.0.0.1:{p}", "--db-path", d / "data", "--dump-dir", d / "dumps", "--no-analytics"); more = f"WorkingDirectory={str(d).replace('%', '%%')}"
    elif k == "memcached": cmd = sd(BIN / "memcached", "-l", "127.0.0.1", "-p", p, "-m", "128")
    elif k == "rabbitmq":
        put(d / "rabbitmq.conf", f"listeners.tcp.1 = 127.0.0.1:{p}\nmanagement.tcp.ip = 127.0.0.1\nmanagement.tcp.port = 15672\ndistribution.listener.interface = 127.0.0.1\n"); put(d / "plugins", "[rabbitmq_management].\n")
        cmd = sd(next((x for x in (Path("/usr/lib/rabbitmq/bin/rabbitmq-server"), BIN / "rabbitmq-server") if x.exists()))); more = "\n".join(["TimeoutStartSec=90", *["Environment=" + sd(f"{a}={b}") for a, b in dict(RABBITMQ_NODENAME="ararya@localhost", RABBITMQ_MNESIA_BASE=d / "data", RABBITMQ_LOG_BASE=d / "log", RABBITMQ_CONFIG_FILE=d / "rabbitmq.conf", RABBITMQ_ENABLED_PLUGINS_FILE=d / "plugins", RABBITMQ_PID_FILE=RUN / "rabbitmq.pid", ERL_EPMD_ADDRESS="127.0.0.1", HOME=d).items()]])
    elif k == "mongodb": (d / "data").mkdir(exist_ok=True); cmd = sd(BIN / "mongod", "--dbpath", d / "data", "--port", p, "--bind_ip", "127.0.0.1", "--unixSocketPrefix", RUN)
    elif k == "typesense": (d / "data").mkdir(exist_ok=True); cmd = sd(BIN / "typesense-server", f"--data-dir={d / 'data'}", "--api-key=ararya", "--listen-address=127.0.0.1", f"--listen-port={p}")
    elif k == "minio": cmd = sd(BIN / "minio", "server", d / "data", "--address", f"127.0.0.1:{p}", "--console-address", f"127.0.0.1:{p + 1}"); more = "Environment=MINIO_ROOT_USER=ararya MINIO_ROOT_PASSWORD=ararya-dev"
    else: cmd = sd("/usr/bin/python3", "-I", Path(__file__).resolve(), "postbox", p)
    if put(UNITS / u, service(SERVICES[k]["name"], cmd, more)): user("daemon-reload")
    user("reset-failed", u); user("start", u); t = time.time()
    while time.time() - t < (60 if k == "rabbitmq" else 25):
        if listens(p): break
        if not active(u): raise Stop(f"{SERVICES[k]['name']} did not start: " + why(u))
        time.sleep(.2)
    else: raise Stop(f"{SERVICES[k]['name']} does not answer")
    if k == "mariadb" and PMA.is_dir():       # phpMyAdmin does not let anybody in without a password
        with contextlib.suppress(Stop): sql(k, "CREATE USER IF NOT EXISTS 'dev'@'localhost' IDENTIFIED BY 'dev'; GRANT ALL PRIVILEGES ON *.* TO 'dev'@'localhost' WITH GRANT OPTION")
    if c["auto"]: user("enable", u)
def own(n, on):
    """Any other program as a service: a command, and the folder it starts in."""
    u = f"ararya-dev-own-{n}.service"
    with change() as c:
        o = c["own"][n]; o["on"] = on
    if on:
        if put(UNITS / u, service(n, sd("/bin/sh", "-c", "exec " + o["cmd"]), f"WorkingDirectory={(o.get('dir') or str(HOME)).replace('%', '%%')}")): user("daemon-reload")
        user("reset-failed", u); user("start", u); time.sleep(.6)
        if not active(u): own(n, False); raise Stop(f"{n} stopped right away: " + why(u))
        if c["auto"]: user("enable", u)
    else: user("disable", u); user("stop", u)
def own_set(o):
    n = clean(o.get("name", ""))
    if not n or n in SERVICES: raise Stop("Give it a name of its own, with letters or numbers")
    if o.get("remove"):
        own(n, False)
        with change() as c: c["own"].pop(n, None)
        (UNITS / f"ararya-dev-own-{n}.service").unlink(missing_ok=True); user("daemon-reload"); return
    if not o.get("cmd", "").strip() or "\n" in o["cmd"]: raise Stop("What should it run?")
    if o.get("dir") and not Path(o["dir"]).expanduser().is_dir(): raise Stop("There is no such folder")
    with change() as c: c["own"][n] = dict(cmd=o["cmd"].strip(), dir=str(Path(o["dir"]).expanduser()) if o.get("dir") else "", on=False)
def group(o):
    """Sites and services that start and stop together, in this order: services first."""
    n = o.get("name", "").strip()[:40]
    if not n: raise Stop("Give the group a name")
    with change() as c:
        if o.get("remove"): c["groups"].pop(n, None)
        else: c["groups"][n] = dict(sites=[x for x in o.get("sites", []) if x in found(c)], services=[x for x in o.get("services", []) if x in SERVICES or x in c["own"]])
def together(n, on):
    c = load(); g = c["groups"].get(n)
    if not g: raise Stop(f"There is no group called {n}")
    if on:
        for k in g["services"]: serve(k, True)
        for x in g["sites"]: onoff(True, x)
    else:
        for x in g["sites"]: onoff(False, x)
        # what another site still needs is not known here, so only what the group names goes
        for k in reversed(g["services"]): serve(k, False)
EVERY = {"minute": "*-*-* *:*:00", "5 minutes": "*-*-* *:0/5:00", "hour": "hourly", "day": "daily", "week": "weekly"}
def cron(o):
    n = clean(o.get("name", "")); u = f"ararya-dev-cron-{n}"
    if not n: raise Stop("Give it a name with letters or numbers")
    if o.get("remove"):
        user("disable", "--now", u + ".timer"); [(UNITS / (u + x)).unlink(missing_ok=True) for x in (".timer", ".service")]
        with change() as c: c["cron"].pop(n, None)
        user("daemon-reload"); return
    if o.get("every") not in EVERY or not o.get("cmd", "").strip() or "\n" in o["cmd"]: raise Stop("It needs a command and how often")
    d = Path(o.get("dir") or HOME).expanduser()
    if not d.is_dir(): raise Stop("There is no such folder")
    c = load(); s = here(c, d); e = around(s["php"], c) if s["php"] else os.environ
    put(UNITS / (u + ".service"), "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {n}", "", "[Service]", "Type=oneshot", "WorkingDirectory=" + str(d).replace("%", "%%"), "Environment=" + sd("PATH=" + e["PATH"], "PHP_INI_SCAN_DIR=" + e.get("PHP_INI_SCAN_DIR", "")), "ExecStart=" + sd("/bin/sh", "-c", o["cmd"].strip()), ""]))
    put(UNITS / (u + ".timer"), "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {n}", "", "[Timer]", f"OnCalendar={EVERY[o['every']]}", "AccuracySec=1s", "Persistent=true" if o["every"] in ("day", "week") else "", "", "[Install]", "WantedBy=timers.target", ""]))
    with change() as c: c["cron"][n] = dict(cmd=o["cmd"].strip(), dir=str(d), every=o["every"])
    user("daemon-reload"); user("enable", "--now", u + ".timer")
def daily(on):
    """Every database once a day, and the last seven of each are kept."""
    u = "ararya-dev-backup"
    if on:
        put(UNITS / (u + ".service"), "\n".join([MINE, "[Unit]", "Description=Ararya Dev: databases", "", "[Service]", "Type=oneshot", "ExecStart=" + sd("/usr/bin/python3", "-I", Path(__file__).resolve(), "db", "backup"), ""]))
        put(UNITS / (u + ".timer"), "\n".join([MINE, "[Unit]", "Description=Ararya Dev: databases", "", "[Timer]", "OnCalendar=daily", "Persistent=true", "", "[Install]", "WantedBy=timers.target", ""])); user("daemon-reload"); user("enable", "--now", u + ".timer")
    else: user("disable", "--now", u + ".timer")
def backups():
    out, bad = [], []
    for k in SQL:
        if not active(f"ararya-dev-{k}.service"): continue
        for d in databases(k):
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
    k, n = x["on"], x["name"]; now = drop(k, n) if n in [d["name"] for d in databases(k)] else None
    try: bring(k, n, DATA / "backups" / name)
    except Stop:
        if now: sql(k, f"DROP DATABASE IF EXISTS {quote(k, n)}"); bring(k, n, now)
        raise
    return now
def named(n):
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,62}", n or ""): raise Stop("Use letters, numbers and _ for the name of a database")
    return n
def sql(k, s, db="", raw=False, **o):
    if not active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
    code, said = run(*client(k, db), *(["-N", "-B"] if k == "mariadb" else ["-A", "-t", "-X", "-q", "-v", "ON_ERROR_STOP=1"]), *([] if raw else ["-e" if k == "mariadb" else "-c", s]), t=600 if raw else 30, **o)
    if code: raise Stop((said.splitlines() or ["It did not work"])[-1][:240])
    return said
def client(k, db=""):
    if k == "mariadb": return [BIN / "mariadb", "--no-defaults", f"--socket={RUN}/mariadb.sock", "-uroot", *([db] if db else [])]
    return [BIN / "psql", "-h", RUN, "-p", load()["ports"].get(k, 5432), "-U", "postgres", "-d", db or "postgres"]
def databases(k):
    if k == "mariadb": out = sql(k, "SELECT s.schema_name, COALESCE(SUM(t.data_length+t.index_length),0), COUNT(t.table_name) FROM information_schema.schemata s LEFT JOIN information_schema.tables t ON t.table_schema=s.schema_name WHERE s.schema_name NOT IN ('mysql','information_schema','performance_schema','sys') GROUP BY 1 ORDER BY 1").replace("\t", "|")
    else: out = sql(k, "SELECT datname, pg_database_size(datname), -1 FROM pg_database WHERE NOT datistemplate AND datname<>'postgres' ORDER BY 1")
    return [dict(name=a, size=int(b), tables=int(n)) for a, b, n in (l.rsplit("|", 2) for l in out.splitlines() if l.count("|") >= 2)]
def known(n):
    """One that exists may have been named by a program, with signs we would not choose"""
    if not re.fullmatch(r"[\w$][\w$ .@-]{0,62}", n or ""): raise Stop("The name of that database can not be used here")
    return n
def quote(k, n): return f"`{known(n)}`" if k == "mariadb" else f'"{known(n)}"'
def make_db(k, n, old=False): (known if old else named)(n); sql(k, f"CREATE DATABASE {quote(k, n)}" + (" CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci" if k == "mariadb" else ""))
def backup(k, n):
    known(n); at = DATA / "backups"; at.mkdir(parents=True, exist_ok=True, mode=0o700); f = at / f"{n}-{time.strftime('%Y%m%d-%H%M%S')}.{k}.sql"
    if not active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
    a = [BIN / "mariadb-dump", *client(k)[1:], "--single-transaction", "--routines", "--triggers", n] if k == "mariadb" else [BIN / "pg_dump", *client(k)[1:-2], "--no-owner", n]
    with open(f, "wb") as o: r = subprocess.run([str(x) for x in a], stdout=o, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL)
    if r.returncode: f.unlink(); raise Stop("The backup did not work: " + r.stderr.decode(errors="replace").strip()[-200:])
    return f
def cells(k, s, db):
    """An answer as columns and rows, for the window."""
    if k == "sqlite":
        with contextlib.closing(sqlite3.connect(f"file:{urllib.request.pathname2url(db)}?mode=rw", uri=True, timeout=5)) as x:
            cur = x.execute(s); rows = [["NULL" if v is None else f"({len(v)} bytes)" if isinstance(v, bytes) else str(v) for v in r] for r in cur.fetchmany(200)]; x.commit(); return [d[0] for d in cur.description or []], rows
    if not active(f"ararya-dev-{k}.service"): raise Stop(f"Start {SERVICES[k]['name']} first")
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
    f = backup(k, n)          # so a wrong click is not the end
    sql(k, f"DROP DATABASE {quote(k, n)}" + ("" if k == "mariadb" else " WITH (FORCE)")); return f
def bring(k, n, f):
    if not Path(f).is_file(): raise Stop("That file is not there")
    if n not in [d["name"] for d in databases(k)]: make_db(k, n, True)
    with open(f, "rb") as i: sql(k, "", n, raw=True, stdin=i)


# ---- mail that goes nowhere: a small server that keeps what the sites send
BOX = DATA / "mail"
async def talk(r, w):
    async def say(s): w.write(s.encode() + b"\r\n"); await w.drain()
    who, rcpt, sender = "", [], ""
    try:
        await say("220 Ararya Dev")
        while l := await asyncio.wait_for(r.readline(), 300):
            s = l.decode(errors="replace").strip(); v = s[:4].upper()
            if v == "EHLO": await say("250-Ararya Dev"); await say("250-AUTH PLAIN LOGIN"); await say("250-8BITMIME"); await say("250-SMTPUTF8"); await say("250 SIZE 52428800")
            elif v == "HELO": await say("250 Ararya Dev")
            elif v == "AUTH":
                a = s.split()
                def dec(x):
                    try: return base64.b64decode(x).decode(errors="replace")
                    except ValueError: return ""
                if len(a) > 1 and a[1].upper() == "LOGIN":
                    if len(a) < 3: await say("334 VXNlcm5hbWU6"); a.append((await r.readline()).decode().strip())
                    who = dec(a[2]); await say("334 UGFzc3dvcmQ6"); await r.readline()
                else:
                    if len(a) < 3: await say("334 "); a.append((await r.readline()).decode().strip())
                    who = (dec(a[2]).split("\0") + ["", ""])[1]
                await say("235 Welcome")
            elif v == "MAIL": sender, rcpt = s.partition(":")[2].split(" ")[0].strip("<> "), []; await say("250 Fine")
            elif v == "RCPT": rcpt.append(s.partition(":")[2].split(" ")[0].strip("<> ")); await say("250 Fine")
            elif v == "DATA":
                await say("354 Go on"); body, size = [], 0
                while (x := await asyncio.wait_for(r.readline(), 120)) not in (b".\r\n", b".\n", b""):
                    size += len(x)
                    if size <= 52428800: body.append(x[1:] if x.startswith(b"..") else x)
                if size > 52428800: await say("552 Too big"); continue
                BOX.mkdir(parents=True, exist_ok=True, mode=0o700); i = str(time.time_ns())
                (BOX / (i + ".json")).write_text(json.dumps({"who": who, "from": sender, "to": rcpt})); (BOX / (i + ".new")).write_bytes(b"".join(body)); (BOX / (i + ".new")).rename(BOX / (i + ".eml"))
                for old in sorted(BOX.glob("*.eml"))[:-500]: old.unlink(missing_ok=True); old.with_suffix(".json").unlink(missing_ok=True)
                rcpt = []; await say("250 Kept")
            elif v in ("RSET", "NOOP"): await say("250 Fine")
            elif v == "QUIT": await say("221 Bye"); break
            else: await say("502 Unknown")
    except (OSError, ValueError, asyncio.TimeoutError, asyncio.IncompleteReadError): pass
    finally: w.close()
async def postbox(p):
    async with await asyncio.start_server(talk, "127.0.0.1", p, limit=1 << 20) as s: await s.serve_forever()
def letter(i):
    if not re.fullmatch(r"\d+", i) or not (BOX / (i + ".eml")).is_file(): raise Stop("That mail is not there any more")
    with open(BOX / (i + ".eml"), "rb") as f: m = email.message_from_binary_file(f, policy=email.policy.default)
    try: x = json.loads(text(BOX / (i + ".json"), "{}"))
    except ValueError: x = {}
    return m, x
def head(i):
    m, x = letter(i)
    def h(k):
        try: return str(m[k] or "")
        except Exception: return ""
    return dict(id=i, time=int(i) // 10**9, subject=h("subject") or "(no subject)", sender=h("from") or x.get("from", ""), to=h("to") or ", ".join(x.get("to", [])), who=x.get("who", ""))
def mails(): return [head(p.stem) for p in sorted(BOX.glob("*.eml"), reverse=True)[:200]]
def part(m, kind):
    try: b = m.get_body((kind,)); return b.get_content() if b else ""
    except Exception: return ""
def plain(h):
    h = re.sub(r"(?is)<(style|script|head)\b.*?</\1>|<!--.*?-->", "", h)
    h = re.sub(r"<[^>]+>", "", re.sub(r"(?i)<br\s*/?>|</(p|div|tr|h\d|li)>", "\n", h))
    return re.sub(r"\n\s*\n\s*\n+", "\n\n", re.sub(r"[ \t]+", " ", html.unescape(h))).strip()
def read(i):
    m, x = letter(i); t, h = part(m, "plain"), part(m, "html")
    if not t and h: t = plain(h)
    return head(i) | dict(text=t[:60000], html=bool(h), links=list(dict.fromkeys(re.findall(r"https?://[^\s\"'<>)\]]+", html.unescape(h or t))))[:12], files=[f.get_filename() or "file" for f in m.iter_attachments()])
def show(i):
    m, _ = letter(i); d = RUN / "mail" / i; shutil.rmtree(d, ignore_errors=True); d.mkdir(parents=True, mode=0o700); h = part(m, "html") or "<pre>" + html.escape(part(m, "plain")) + "</pre>"
    for n, p in enumerate(m.walk()):       # pictures inside the mail
        cid = str(p.get("content-id") or "").strip("<> ")
        if cid and p.get_content_maintype() == "image" and "cid:" + cid in h:
            with contextlib.suppress(Exception): f = d / f"{n}.{re.sub('[^a-z0-9]', '', p.get_content_subtype())}"; f.write_bytes(p.get_payload(decode=True)); h = h.replace("cid:" + cid, f.name)
    for p in m.iter_attachments():
        with contextlib.suppress(Exception): (d / re.sub(r"[^\w.-]", "_", Path(p.get_filename() or "file").name)).write_bytes(p.get_payload(decode=True) or b"")
    f = d / "mail.html"; f.write_text('<!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="script-src \'none\'; object-src \'none\'; frame-src \'none\'; base-uri \'none\'; form-action \'none\'">' + h); return f


# ---- a new site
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
    if d not in [y["name"] for y in databases(db)]: tell(step="Making the database"); make_db(db, d)
    c = text(p / "wp-config-sample.php")
    for a, v in (("database_name_here", d), ("username_here", "root"), ("password_here", ""), ("'localhost'", f"'127.0.0.1:{load()['ports'][db]}'")): c = c.replace(a, v, 1)
    c = re.sub(r"put your unique phrase here", lambda m: secrets.token_urlsafe(48), c); f = p / "wp-config.php"; f.touch(mode=0o600); f.write_text(c)
def dbname(n): d = re.sub(r"[^a-z0-9_]", "_", n); return d if d[0].isalpha() else "db_" + d
def workspace(n, branch, copy=True):
    """The same project on another branch, next to the first, with an address and a database of its own."""
    c = load(); s = site(c, n); src = Path(s["dir"]); b = branch.strip()
    if not b or run("git", "check-ref-format", "--branch", b)[0] or b.startswith("-"): raise Stop("That is not a name for a branch")
    if not (src / ".git").exists(): raise Stop("This site is not in Git yet")
    if run("git", "-C", src, "rev-parse", "--verify", "--quiet", "HEAD")[0]: raise Stop("Commit something in this project first. The copy starts from your last commit")
    name = clean(f"{s['name']}-{b}"); p = src.parent / name
    if p.exists() or name in found(c): raise Stop("That one is there already")
    e = around(s["php"], c) if s["php"] else dict(os.environ); known = run("git", "-C", src, "rev-parse", "--verify", "--quiet", "refs/heads/" + b)[0] == 0
    do("Making the branch" if not known else "Getting the branch", ["git", "-C", src, "worktree", "add", *([] if known else ["-b", b]), str(p), *([b] if known else [])], src, e)
    if (src / ".env").is_file():
        shutil.copyfile(src / ".env", p / ".env"); os.chmod(p / ".env", 0o600); v = env_read(p / ".env"); k = {"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(v.get("DB_CONNECTION", "")); new = {"APP_URL": url(s | {"name": name}, ports80())}
        if k and copy and v.get("DB_DATABASE") and active(f"ararya-dev-{k}.service"):
            tell(step="Copying the database"); d = dbname(name); f = backup(k, v["DB_DATABASE"]); bring(k, d, f); f.unlink(); new["DB_DATABASE"] = d
        elif v.get("DB_CONNECTION") == "sqlite" and (src / "database/database.sqlite").is_file() and not v.get("DB_DATABASE"): shutil.copyfile(src / "database/database.sqlite", p / "database/database.sqlite")
        env_write(p / ".env", new)
    if (p / "composer.json").is_file(): do("Installing PHP packages", ["composer", "install", "--no-interaction", "--no-progress"], p, e)
    if (p / "package.json").is_file() and shutil.which("npm"): do("Installing JavaScript packages", ["npm", "install", "--no-fund", "--no-audit"], p, e)
    with change() as c:
        if name not in found(c): c["links"][name] = str(p)
        c["sites"][name] = {a: v for a, v in c["sites"].get(s["name"], {}).items() if a in ("php", "secure", "server")}
    apply(load(), True); tell(done=True, name=name, url=url(site(load(), name), ports80()))
def new(o):
    name = clean(o.get("name", "")); kit, db, git = o.get("kit", ""), o.get("db") or "sqlite", o.get("clone", "")
    if not name: raise Stop("Give it a name with letters or numbers")
    if kit not in KITS and kit not in MADE: raise Stop("The starter kits are: " + ", ".join(k for k in [*KITS, *MADE] if k))
    if db not in ("sqlite", *SQL): raise Stop("The databases are: sqlite, " + ", ".join(SQL))
    if git and not re.match(r"(https://|ssh://|git@[\w.-]+:)[^\s]+$", git): raise Stop("Use a Git address that starts with https:// or git@")
    c = load(); at = Path(o.get("folder") or c["parks"][0] if c["parks"] else HOME / "Sites").expanduser()
    if name in found(c): raise Stop("There is already a site with that name")
    if (at / name).exists(): raise Stop(f"{short(at / name)} exists already")
    if not able(): raise Stop("Set Ararya Dev up first: a few packages are missing")
    if kit == "wordpress" and db != "mariadb": db = "mariadb"          # it speaks nothing else
    if not shutil.which("composer") and MADE.get(kit, ("", "c"))[1] not in ("", "npm"): raise Stop("Set Ararya Dev up first: composer is missing")
    k = o.get("php") if o.get("php") in phps() else default(c); e = around(k, c) if k or MADE.get(kit, ("", ""))[1] != "npm" else dict(os.environ); at.mkdir(parents=True, exist_ok=True); p = at / name
    if db in SQL and (kit in KITS or kit == "wordpress"): tell(step=f"Starting {SERVICES[db]['name']}"); serve(db, True)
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
    with change() as c:
        if str(at) not in c["parks"]: c["links"][name] = str(p)
        x = c["sites"].setdefault(name, {})
        if k != default(c): x["php"] = k
    if (p / "artisan").is_file() and (p / ".env").is_file():
        env = {"APP_NAME": o.get("name").strip(), "APP_URL": url(site(c, name), ports80())}
        if db in SQL:
            d = dbname(name)
            if d not in [y["name"] for y in databases(db)]: tell(step="Making the database"); make_db(db, d)
            env |= {"DB_CONNECTION": "mariadb" if db == "mariadb" else "pgsql", "DB_HOST": "127.0.0.1", "DB_PORT": c["ports"][db], "DB_DATABASE": d, "DB_USERNAME": "root" if db == "mariadb" else "postgres", "DB_PASSWORD": ""}
        env |= {"MAIL_MAILER": "smtp", "MAIL_HOST": "127.0.0.1", "MAIL_PORT": c["ports"].get("mail", 2525), "MAIL_USERNAME": "${APP_NAME}"} if o.get("mail", True) else {}
        env_write(p / ".env", env)
        if not env_read(p / ".env").get("APP_KEY"): do("Making its key", ["php", "artisan", "key:generate"], p, e)
        if db == "sqlite" and env_read(p / ".env").get("DB_CONNECTION") == "sqlite": (p / "database/database.sqlite").touch()
        do("Making the tables", ["php", "artisan", "migrate", "--force", "--no-interaction"], p, e)
        if o.get("mail", True): serve("mail", True)
    if (p / "package.json").is_file() and o.get("npm", True) and shutil.which("npm"):
        do("Installing JavaScript packages", ["npm", "install", "--no-fund", "--no-audit"], p, e)
        if '"build"' in text(p / "package.json") and (p / "artisan").is_file(): do("Building the front end", ["npm", "run", "build"], p, e)
    if o.get("git") and not (p / ".git").exists():
        do("Starting Git", ["git", "init", "-q"], p, e); do("Adding the files", ["git", "add", "-A"], p, e)
        if run("git", "-C", p, "commit", "-qm", "Set up a fresh Laravel app")[0]: tell(line="Git does not know your name yet, so nothing was committed")
    tell(step="Opening the doors"); apply(load(), True)
    if site(load(), name)["app"]: helper(name, "app", True)
    tell(done=True, name=name, url=url(site(load(), name), ports80()))


# ---- everything the window shows
def version(p):
    m = re.search(r"const VERSION = '([\d.]+)", text(Path(p) / "vendor/laravel/framework/src/Illuminate/Foundation/Application.php")); return m[1] if m else ""
def state():
    c = load(); plain = ports80(); sites = found(c); can = {n: procs(s) for n, s in sites.items()}; units = {unit(n, w): (n, w) for n in sites for w in can[n]}
    sv = {f"ararya-dev-{k}.service": k for k in SERVICES}; on = set(active(WEB, *units, *sv)); have = shutil.which("pacman") is not None
    out = []
    for n, s in sites.items():
        e = env_read(Path(s["dir"]) / ".env") if s["dir"] else {}; d = e.get("DB_CONNECTION", "")
        run_ = [w for u, (m, w) in units.items() if m == n and u in on]
        out.append(s | dict(url=url(s, plain), short=short(s["dir"]) if s["dir"] else s["proxy"], version=version(s["dir"]) if s["kind"] == "Laravel" else "", start=(s["cmd"] or runs(s["dir"])[1]) if s["app"] else "", tools=tools(s), branch=(re.findall(r"refs/heads/(.+)", text(Path(s["dir"]) / ".git/HEAD")) or [""])[0] if s["dir"] else "", can=list(can[n]), running=run_, shared=shared(n) if "share" in run_ else "", ready=s["kind"] != "Laravel" or (Path(s["dir"]) / "vendor").is_dir(),
            db={"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(d, d), dbname=(e.get("DB_DATABASE") if (e.get("DB_DATABASE") or "").startswith("/") else str(Path(s["dir"]) / "database/database.sqlite")) if d == "sqlite" else e.get("DB_DATABASE", ""), debug=e.get("APP_DEBUG", "")))
    serv = []
    for u, k in sv.items():
        x = SERVICES[k]; r = dict(id=k, name=x["name"], note=x["note"], port=c["ports"].get(k, x["port"]), on=u in on, have=ready(k), sql=k in SQL, dbs=[], aur=" ".join(x["need"]) if x.get("aur") else "", own=False, cmd="", page={"meilisearch": f"http://127.0.0.1:{c['ports'].get(k, 7700)}", "rabbitmq": "http://127.0.0.1:15672", "minio": f"http://127.0.0.1:{c['ports'].get(k, 9000) + 1}", "mariadb": url(dict(name="phpmyadmin", secure=False), plain) if PMA.is_dir() else ""}.get(k, ""))
        if r["on"] and r["sql"]:
            with contextlib.suppress(Stop, ValueError): r["dbs"] = [d | dict(used=[s["name"] for s in out if s["db"] == k and s["dbname"] == d["name"]]) for d in databases(k)]
        serv.append(r)
    mine = set(active(*[f"ararya-dev-own-{n}.service" for n in c["own"]]))
    serv += [dict(id=n, name=n, note=o["cmd"], port=0, on=f"ararya-dev-own-{n}.service" in mine, have=True, sql=False, dbs=[], aur="", own=True, cmd=o["cmd"], page="") for n, o in c["own"].items()]
    lim = LIMITS | c["limits"]
    return dict(groups=[dict(name=n, **g) for n, g in c["groups"].items()], cron=[dict(name=n, **o) for n, o in c["cron"].items()], daily=c["daily"], apache=(BIN / "httpd").exists(), nginx=(BIN / "nginx").exists(), mise=(BIN / "mise").exists(), pma=PMA.is_dir(), kits=[dict(id=k, name=v[0]) for k, v in MADE.items()], on=WEB in on, need=missing(NEED) if have else [], plain=plain, trusted=trusted(), sites=sorted(out, key=lambda s: s["name"]), services=serv, parks=[dict(dir=p, short=short(p), there=Path(p).is_dir()) for p in c["parks"]], php=default(c),
        phps=[dict(id=k, version=p["version"], fpm=bool(p["fpm"]), xdebug=(Path(p["dir"]) / "xdebug.so").exists()) for k, p in phps().items()], limits=lim, xdebug=c["xdebug"], auto=c["auto"], legacy="8.3" not in phps() and not (BIN / "php-legacy").exists(), tunnel=(BIN / "cloudflared").exists(), mails=len(list(BOX.glob("*.eml"))) if BOX.is_dir() else 0)
def trusted():
    f = DATA / "ca/root.crt"
    return f.exists() and text(DATA / "ca/trusted") == text(f)
def log(n):
    """The newest entries of the Laravel log, with their traces folded away."""
    s = site(load(), n); fs = sorted((Path(s["dir"]) / "storage/logs").glob("laravel*.log"), key=lambda f: f.stat().st_mtime)
    if not fs: return []
    with open(fs[-1], "rb") as f: f.seek(max(0, fs[-1].stat().st_size - 400000)); t = f.read().decode(errors="replace")
    out = []
    for m in re.finditer(r"^\[(\d{4}-\d\d-\d\d[T ][\d:]+)[^\]]*\] \S+?\.(\w+): (.*?)(?=^\[\d{4}-\d\d-\d\d|\Z)", t, re.M | re.S):
        a, _, b = m[3].strip().partition("\n"); a = re.sub(r' \{"(?:exception|userId)".*$', "", a); out.append(dict(time=m[1].replace("T", " "), level=m[2].lower(), text=a[:600], more=b[:4000]))
    return out[::-1][:100]


# ---- things that need the password, in a terminal
def step(words, *a, **k):
    print(f"\033[1;36m::\033[0m {words}", flush=True)
    if subprocess.run([str(x) for x in a], **k).returncode: raise Stop("That did not work. The reason is above.")
def sockets():
    """Ports 80 and 443 belong to the system. A small helper of systemd hands them on, so the web server itself never needs more rights than you have."""
    out = {}
    for n, a, b in (("http", 80, HTTP), ("https", 443, HTTPS)):
        out[f"ararya-dev-{n}.socket"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: port {a}, only from this computer\n\n[Socket]\nListenStream=127.0.0.1:{a}\nListenStream=[::1]:{a}\n\n[Install]\nWantedBy=sockets.target\n"
        out[f"ararya-dev-{n}.service"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: hands port {a} to {b}\nRequires=ararya-dev-{n}.socket\n\n[Service]\nExecStart=/usr/lib/systemd/systemd-socket-proxyd --exit-idle-time=5min 127.0.0.1:{b}\nDynamicUser=yes\nPrivateTmp=yes\nProtectHome=yes\nNoNewPrivileges=yes\n"
    return out
def install(p):
    gone = missing(p)
    if gone: step("Installing what is missing. pacman shows the list and asks first", "sudo", "pacman", "-S", "--needed", *gone)
def setup(what=""):
    if what:
        extra = {"legacy": ["php-legacy", "php-legacy-fpm", "php-legacy-sqlite", "php-legacy-gd", "php-legacy-pgsql"], "xdebug": ["xdebug"], "share": ["cloudflared"], "apache": ["apache"], "nginx": ["nginx"], "mise": ["mise"], "phpmyadmin": ["phpmyadmin"], **{k: v["need"] for k, v in SERVICES.items() if not v.get("aur")}}
        if what in SERVICES and SERVICES[what].get("aur"): raise Stop(f"{SERVICES[what]['name']} is not in Arch itself, only in the AUR: " + " ".join(SERVICES[what]["need"]))
        if what not in extra: raise Stop("There is: " + ", ".join(extra))
        install(extra[what]); global _php; _php = None; apply(load()); return
    install(NEED)
    for a in (80, 443):
        if listens(a) and not ports80(): print(f"   Port {a} is in use by another program. Your sites get addresses with :{HTTP} instead."); break
    else:
        if any(text(ROOTDIR / n) != s for n, s in sockets().items()):
            for n, s in sockets().items(): step(f"Writing {ROOTDIR / n}", "sudo", "tee", ROOTDIR / n, input=s.encode(), stdout=subprocess.DEVNULL)
            step("Reading them", "sudo", "systemctl", "daemon-reload")
        step("Opening ports 80 and 443, only for this computer", "sudo", "systemctl", "enable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket")
    Path(load()["parks"][0] if load()["parks"] else HOME / "Sites").mkdir(parents=True, exist_ok=True)
    with change(): pass
    _php_reset(); apply(load(), True)
def _php_reset():
    global _php; _php = None
def stores(): return [d for d in (HOME / ".pki/nssdb", HOME / ".local/share/pki/nssdb") if (d / "cert9.db").exists()]
def trust(on):
    f = DATA / "ca/root.crt"; mark = DATA / "ca/trusted"
    if on:
        authority(); print("   Browsers will accept the certificates Ararya Dev makes for your own sites.\n   It can only vouch for names that end in .localhost, and its key stays in " + short(DATA / "ca") + ".")
        step("Telling the system", "sudo", "trust", "anchor", "--store", f)
        for d in stores(): run("certutil", "-d", f"sql:{d}", "-A", "-t", "C,,", "-n", "Ararya Dev", "-i", f)       # Chromium and its family
        mark.write_text(text(f)); print("   Restart your browser once.")
    elif f.exists():
        step("Telling the system", "sudo", "trust", "anchor", "--remove", f); mark.unlink(missing_ok=True)
        for d in stores(): run("certutil", "-d", f"sql:{d}", "-D", "-n", "Ararya Dev")
def off():
    halt(); step("Closing ports 80 and 443", "sudo", "systemctl", "disable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket", "ararya-dev-http.service", "ararya-dev-https.service")
    step("Removing the helpers", "sudo", "rm", "-f", *[ROOTDIR / n for n in sockets()])
    if trusted(): trust(False)
    print("   Your sites, databases and packages stay.")


# ---- commands
def halt():
    c = load(); u = [p.name for p in UNITS.glob("ararya-dev-*.service")]
    user("stop", *[unit(n, w) for n in found(c) for w in PROCS], *[x for x in u if not x.startswith("ararya-dev-cron-") and x != "ararya-dev-backup.service"])
def onoff(on, n=""):
    if not n:
        if not on: halt(); return
        c = load(); apply(c, True)
        for k in c.get("on", []): serve(k, True)
        for s in found(c).values():
            if not s["off"]:
                for w in s["wants"]:
                    if w != "share" and not active(unit(s["name"], w)):      # never open to the internet again by itself
                        with contextlib.suppress(Stop): begin(c, s, w)
        return
    with change() as c:
        s = site(c, n); c["sites"].setdefault(s["name"], {})["off"] = not on
        if not on: c["sites"][s["name"]]["with"] = [w for w in s["wants"] if w != "share"]
    if on:
        apply(c, True); k = {"mysql": "mariadb", "mariadb": "mariadb", "pgsql": "postgresql"}.get(env_read(Path(s["dir"]) / ".env").get("DB_CONNECTION", "") if s["dir"] else "")
        e = env_read(Path(s["dir"]) / ".env") if k else {}
        if k and ready(k) and str(c["ports"].get(k)) == e.get("DB_PORT") and e.get("DB_HOST") in ("127.0.0.1", "localhost"): serve(k, True)
        for w in s["wants"]:
            if w != "share": begin(c, s, w)
    else: user("stop", *[unit(s["name"], w) for w in PROCS]); apply(c)
def option(n, k, v):
    with change() as c: c["sites"].setdefault(site(c, n)["name"], {})[k] = v
    s = site(c, n)
    # links that Laravel makes outside of a page visit come from here
    if k == "secure" and s["dir"] and re.match(rf"https?://{re.escape(s['name'])}\.localhost(:\d+)?/?$", env_read(Path(s["dir"]) / ".env").get("APP_URL", "")): env_write(Path(s["dir"]) / ".env", {"APP_URL": url(s, ports80())})
    apply(c)
def here(c, at=None):
    at = Path(at or os.getcwd()).resolve(); s = next((s for s in found(c).values() if s["dir"] and at.is_relative_to(Path(s["dir"]).resolve())), None)
    return s or dict(php=default(c), dir=str(at), name="")
def settings(o):
    with change() as c:
        for k, v in o.get("limits", {}).items():
            if k not in LIMITS or not re.fullmatch(r"\d{1,6}[MG]?|-1", str(v)): raise Stop("That is not a limit PHP knows")
            c["limits"][k] = str(v)
        for k in ("xdebug", "auto", "daily"):
            if k in o: c[k] = bool(o[k])
    if "daily" in o: daily(c["daily"])
    apply(c)
    if "auto" in o and not o["auto"] or not active(WEB): autostart(c, [default(c)] if default(c) else [])
def remove(n):
    c = load(); s = site(c, n); onoff(False, n)
    with change() as c:
        c["links"] = {k: v for k, v in c["links"].items() if clean(k) != s["name"]}; c["proxies"].pop(s["name"], None); c["sites"].pop(s["name"], None)
    if not s["linked"]: subprocess.run(["gio", "trash", s["dir"]], check=True, capture_output=True)      # linked ones only leave the list
    apply(c)
def main():
    a = sys.argv[1:]; w = a[0] if a else ""; x = (a[1:] + ["", "", "", ""])[:4]
    def flag(n, d=""):
        if n in a: i = a.index(n); v = a[i + 1] if i + 1 < len(a) else ""; return v
        return d
    if w == "": return sheet()
    if w in ("help", "-h", "--help"): return print(__doc__)
    if w == "state": return print(json.dumps(state()))
    if w == "start": onoff(True, x[0])
    elif w == "stop": onoff(False, x[0])
    elif w == "restart": halt(); onoff(True)
    elif w == "make": return new(json.loads(x[0]))
    elif w in ("new", "clone"):
        o = dict(name=x[0], kit=flag("--kit"), db=flag("--db"), git="--git" in a)
        if w == "clone": o |= dict(clone=x[0], name=x[1] if x[1] and not x[1].startswith("--") else re.sub(r"\.git$", "", x[0].rstrip("/")).split("/")[-1].split(":")[-1], git=False)
        return new(o)
    elif w == "park":
        p = Path(x[0] or os.getcwd()).expanduser().resolve()
        if not p.is_dir(): raise Stop("There is no such folder")
        if p in (HOME, Path("/")): raise Stop("That would make a site of every folder you have. Choose a smaller one")
        with change() as c: c["parks"] = [*dict.fromkeys([*c["parks"], str(p)])]
        apply(c)
    elif w == "unpark":
        with change() as c:
            if str(Path(x[0]).expanduser().absolute()) not in c["parks"]: raise Stop("That folder is not on the list")
            c["parks"].remove(str(Path(x[0]).expanduser().absolute()))
        apply(c)
    elif w == "link":
        p = Path(x[1] or os.getcwd()).expanduser().resolve(); n = clean(x[0] or p.name)
        if not n or not p.is_dir(): raise Stop("There is no such folder")
        if not front(p)[0] and "--anyway" not in a: raise Stop(f"{short(p)} does not look like a web project, so there is nothing to open in a browser. If it has a server of its own, start it and give it a name in Settings")
        with change() as c:
            if n in found(c): raise Stop("There is already a site with that name")
            c["links"][n] = str(p)
        apply(c, able())
    elif w == "proxy":
        n = clean(x[0]); m = re.fullmatch(r"(?:https?://)?(localhost|127\.0\.0\.1|\[::1\]):(\d{1,5})/?", x[1])
        if not n or not m: raise Stop("Use an address on this computer, for example http://localhost:5173")
        with change() as c:
            if n in found(c): raise Stop("There is already a site with that name")
            c["proxies"][n] = f"http://{m[1]}:{m[2]}"
        apply(c, able())
    elif w == "unlink":
        s = site(load(), x[0])
        if not s["linked"]: raise Stop("It is in a parked folder. Move the folder away, or remove the site in the window")
        remove(x[0])
    elif w == "remove": remove(x[0])
    elif w == "php":
        k = {"default": ""}.get(x[0], x[0])
        if k and k not in phps(): raise Stop("There is: " + ", ".join(phps()))
        if x[1]: option(x[1], "php", k)
        else:
            with change() as c: c["php"] = k
            apply(c)
    elif w in ("secure", "unsecure"): option(x[0], "secure", w == "secure")
    elif w in ("run", "halt"): helper(x[0], x[1], w == "run")
    elif w == "service":
        if x[0] not in ("start", "stop"): raise Stop("start or stop?")
        serve(x[1], x[0] == "start")
    elif w == "db":
        k = flag("--on") or next((s for s in SQL if active(f"ararya-dev-{s}.service")), "mariadb")
        if k not in SQL: raise Stop("--on mariadb or --on postgresql")
        if x[0] in ("", "list"): return [print(f"{d['name']}  {d['size'] // 1024} KB") for d in databases(k)] and None
        if x[0] == "create": make_db(k, x[1])
        elif x[0] == "drop": return print(json.dumps({"done": True, "kept": short(drop(k, known(x[1])))}))
        elif x[0] == "backup": return print(json.dumps({"done": True, "kept": short(backup(k, x[1])) if x[1] and not x[1].startswith("--") else f"{len(backups())} databases"}))
        elif x[0] == "import": bring(k, named(x[1]), x[2])
        elif x[0] == "kept": return print(json.dumps(kept()))
        elif x[0] == "restore": return print(json.dumps({"done": True, "kept": short(f) if (f := undo(x[1])) else ""}))
        elif x[0] == "shell": os.execv(client(k)[0], [str(y) for y in client(k, x[1])])
        else: raise Stop("list, create, drop, backup, kept, restore, import or shell")
    elif w == "env":
        f = Path(site(load(), x[0])["dir"]) / ".env"
        if len(a) < 3: return print(text(f), end="")
        if len(a) == 3: return print(env_read(f).get(a[2], ""))
        env_write(f, {a[2]: a[3]})
    elif w == "set": settings(json.loads(x[0]))
    elif w == "server":
        if x[1] not in ("caddy", "apache", "nginx"): raise Stop("caddy, apache or nginx?")
        if x[1] != "caddy" and not (BIN / {"apache": "httpd", "nginx": "nginx"}[x[1]]).exists(): raise Stop(f"{x[1].capitalize()} is not installed yet: ararya dev setup {x[1]}")
        option(x[0], "server", x[1])
    elif w == "command": option(x[0], "cmd", x[1].strip())
    elif w == "tool":
        s = site(load(), x[0])
        if not re.fullmatch(r"[a-z][a-z0-9-]*@[\w.-]+", x[1]): raise Stop("Write it like node@22 or python@3.13")
        if not (BIN / "mise").exists(): raise Stop("This needs the package mise: ararya dev setup mise")
        if subprocess.run(["mise", "use", "--path", "mise.toml", x[1]], cwd=s["dir"]).returncode: raise Stop("That version could not be installed. The reason is above")
    elif w == "workspace": return workspace(x[0], x[1], "--empty" not in a)
    elif w == "group":
        if x[0] in ("start", "stop"): together(x[1], x[0] == "start")
        else: group(json.loads(x[0]))
    elif w == "own": own_set(json.loads(x[0]))
    elif w == "cron": cron(json.loads(x[0]))
    elif w == "look": return print(json.dumps(look(x[0], x[1], x[2], x[3])))
    elif w == "conf":
        f = {"php": CONF / "ararya/dev/php.ini", "caddy": CONF / f"ararya/dev/caddy/{clean(x[1])}.caddy", "nginx": CONF / f"ararya/dev/nginx/{clean(x[1])}.conf"}.get(x[0])
        if not f: raise Stop("php, caddy or nginx?")
        if not f.exists(): put(f, {"php": "; Your own settings for PHP. They come after those of Ararya Dev\n", "caddy": f"# Your own rules for {x[1]}, inside its site block\n", "nginx": f"# Your own rules for {x[1]}, inside its server block\n"}[x[0]])
        return print(json.dumps({"file": str(f)}))
    elif w == "mail": return print(json.dumps(mails()))
    elif w == "read": return print(json.dumps(read(x[0])))
    elif w == "show": subprocess.Popen(["xdg-open", str(show(x[0]))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    elif w == "empty":
        for f in [*BOX.glob("*.eml"), *BOX.glob("*.json")]: f.unlink(missing_ok=True)
        shutil.rmtree(RUN / "mail", ignore_errors=True)
    elif w == "postbox": return asyncio.run(postbox(int(x[0])))
    elif w == "log": return print(json.dumps(log(x[0])))
    elif w == "said": return print(json.dumps(run("journalctl", "--user", "-u", unit(site(load(), x[0])["name"], x[1]), "-n", "300", "-o", "cat", "--no-pager")[1].splitlines()))
    elif w == "logs": s = site(load(), x[0]); os.execvp("tail", ["tail", "-n", "60", "-F", *map(str, sorted((Path(s["dir"]) / "storage/logs").glob("*.log")))])
    elif w == "open": subprocess.Popen(["xdg-open", url(site(load(), x[0]), ports80())], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    elif w in ("artisan", "tinker", "composer", "shell", "exec"):
        c = load(); s = site(c, x[0]) if w in ("shell", "exec") and x[0] else here(c); e = around(s["php"], c); e.pop("COMPOSER_NO_INTERACTION", None); os.chdir(s["dir"])
        sh = os.environ.get("SHELL") or "/bin/sh"
        cmd = {"artisan": ["php", "artisan", *a[1:]], "tinker": ["php", "artisan", "tinker", *a[1:]], "composer": ["composer", *a[1:]], "shell": [sh], "exec": a[2:]}[w]
        if not cmd: raise Stop("What should run?")
        os.execvpe(cmd[0], cmd, e)
    else: raise Stop(f"There is no command {w}. See: ararya dev help")
    print(json.dumps({"done": True}) if not sys.stdout.isatty() else "Done.")
def sheet():
    s = state()
    if s["need"]: print("Missing: " + ", ".join(s["need"]) + ". Set it up: ararya dev setup")
    print("Web server: " + ("on" if s["on"] else "off") + f", PHP {s['php'] or 'missing'}")
    for x in s["sites"]: print(f"  {'-' if x['off'] else '*'} {x['name']:<24} {x['url']:<44} {'' if not x['dir'] or x['kind'] == 'Static' else 'PHP ' + x['php']}  {', '.join(PROCS[r] for r in x['running'])}")
    if not s["sites"]: print("  No sites yet. Make one: ararya dev new blog")
    print("Services: " + (", ".join(f"{x['name']} on {x['port']}" for x in s["services"] if x["on"]) or "none"))


if __name__ == "__main__":
    w = sys.argv[1] if len(sys.argv) > 1 else ""
    if w in ("setup", "trust", "untrust", "off"):
        end = "Done."
        try: setup(sys.argv[2] if len(sys.argv) > 2 else "") if w == "setup" else off() if w == "off" else trust(w == "trust")
        except Stop as e: end = str(e)
        except KeyboardInterrupt: end = "Stopped."
        print("\n" + end)
        if "--wait" in sys.argv and sys.stdin.isatty():
            with contextlib.suppress(EOFError, KeyboardInterrupt): input("Press Enter to close this window.")
        sys.exit(end != "Done.")
    try: main()
    except (Stop, OSError, ValueError, subprocess.CalledProcessError) as e:
        print(str(e) if sys.stdout.isatty() else json.dumps({"error": str(e)})); sys.exit(1)
    except KeyboardInterrupt: sys.exit(130)
