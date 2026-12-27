"""Which folders are sites, what kind each one is, and its address."""
import contextlib, json, os, re
from pathlib import Path
from . import config, versions
from .base import BIN, HTTP, HTTPS, run, SHARE, Stop, text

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

def found(c):
    out = {}
    def add(name, p, linked):
        name = config.clean(name); root, kind = front(p)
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
        o = c["sites"].get(n, {}); s |= dict(php=o["php"] if o.get("php") in versions.phps() else versions.default(c), own=o.get("php") in versions.phps(), secure=bool(o.get("secure")), off=bool(o.get("off")), wants=o.get("with", []), share=o.get("share", 0), dumps=bool(o.get("dumps")), server=o.get("server") or "caddy", cmd=o.get("cmd", ""), port=o.get("port", 0), app=bool(o.get("cmd")) or s["kind"] not in (*WITH_PHP, "Static", "Proxy"))
    return out

def site(c, n):
    s = found(c).get(config.clean(n))
    if not s: raise Stop(f"There is no site called {n}")
    return s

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

def here(c, at=None):
    at = Path(at or os.getcwd()).resolve(); s = next((s for s in found(c).values() if s["dir"] and at.is_relative_to(Path(s["dir"]).resolve())), None)
    return s or dict(php=versions.default(c), dir=str(at), name="")
