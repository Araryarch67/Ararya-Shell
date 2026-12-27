"""PHP versions and settings, .env, and commands inside a project."""
import json, os, re, subprocess
from pathlib import Path
from .. import config, dotenv, power, projects, server, versions
from ..base import BIN, CONF, put, Stop, text
from . import word


@word("php")
def php_(w, a, x):
    k = {"default": ""}.get(x[0], x[0])
    if k and k not in versions.phps(): raise Stop("There is: " + ", ".join(versions.phps()))
    if x[1]: power.option(x[1], "php", k)
    else:
        with config.change() as c: c["php"] = k
        server.apply(c)
    return True

@word("env")
def env(w, a, x):
    f = Path(projects.site(config.load(), x[0])["dir"]) / ".env"
    if len(a) < 3: return print(text(f), end="")
    if len(a) == 3: return print(dotenv.env_read(f).get(a[2], ""))
    dotenv.env_write(f, {a[2]: a[3]})
    return True

@word("set")
def settings_(w, a, x):
    power.settings(json.loads(x[0]))
    return True

@word("tool")
def tool(w, a, x):
    s = projects.site(config.load(), x[0])
    if not re.fullmatch(r"[a-z][a-z0-9-]*@[\w.-]+", x[1]): raise Stop("Write it like node@22 or python@3.13")
    if not (BIN / "mise").exists(): raise Stop("This needs the package mise: ararya dev setup mise")
    if subprocess.run(["mise", "use", "--path", "mise.toml", x[1]], cwd=s["dir"]).returncode: raise Stop("That version could not be installed. The reason is above")
    return True

@word("conf")
def conf(w, a, x):
    f = {"php": CONF / "ararya/dev/php.ini", "caddy": CONF / f"ararya/dev/caddy/{config.clean(x[1])}.caddy", "nginx": CONF / f"ararya/dev/nginx/{config.clean(x[1])}.conf"}.get(x[0])
    if not f: raise Stop("php, caddy or nginx?")
    if not f.exists(): put(f, {"php": "; Your own settings for PHP. They come after those of Ararya Dev\n", "caddy": f"# Your own rules for {x[1]}, inside its site block\n", "nginx": f"# Your own rules for {x[1]}, inside its server block\n"}[x[0]])
    return print(json.dumps({"file": str(f)}))

@word("artisan", "tinker", "composer", "shell", "exec")
def inside(w, a, x):
    c = config.load(); s = projects.site(c, x[0]) if w in ("shell", "exec") and x[0] else projects.here(c); e = versions.around(s["php"], c); e.pop("COMPOSER_NO_INTERACTION", None); os.chdir(s["dir"])
    sh = os.environ.get("SHELL") or "/bin/sh"
    cmd = {"artisan": ["php", "artisan", *a[1:]], "tinker": ["php", "artisan", "tinker", *a[1:]], "composer": ["composer", *a[1:]], "shell": [sh], "exec": a[2:]}[w]
    if not cmd: raise Stop("What should run?")
    os.execvpe(cmd[0], cmd, e)
    return True
