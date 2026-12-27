"""Making, adding, changing and removing sites."""
import json, os, re, subprocess
from pathlib import Path
from .. import config, create, power, projects, server
from ..base import BIN, HOME, short, Stop
from . import flag, word


@word("make")
def make(w, a, x):
    return create.new(json.loads(x[0]))

@word("new", "clone")
def create_(w, a, x):
    o = dict(name=x[0], kit=flag(a, "--kit"), db=flag(a, "--db"), git="--git" in a)
    if w == "clone": o |= dict(clone=x[0], name=x[1] if x[1] and not x[1].startswith("--") else re.sub(r"\.git$", "", x[0].rstrip("/")).split("/")[-1].split(":")[-1], git=False)
    return create.new(o)

@word("park")
def park(w, a, x):
    p = Path(x[0] or os.getcwd()).expanduser().resolve()
    if not p.is_dir(): raise Stop("There is no such folder")
    if p in (HOME, Path("/")): raise Stop("That would make a site of every folder you have. Choose a smaller one")
    with config.change() as c: c["parks"] = [*dict.fromkeys([*c["parks"], str(p)])]
    server.apply(c)
    return True

@word("unpark")
def unpark(w, a, x):
    with config.change() as c:
        if str(Path(x[0]).expanduser().absolute()) not in c["parks"]: raise Stop("That folder is not on the list")
        c["parks"].remove(str(Path(x[0]).expanduser().absolute()))
    server.apply(c)
    return True

@word("link")
def link(w, a, x):
    p = Path(x[1] or os.getcwd()).expanduser().resolve(); n = config.clean(x[0] or p.name)
    if not n or not p.is_dir(): raise Stop("There is no such folder")
    if not projects.front(p)[0] and "--anyway" not in a: raise Stop(f"{short(p)} does not look like a web project, so there is nothing to open in a browser. If it has a server of its own, start it and give it a name in Settings")
    with config.change() as c:
        if n in projects.found(c): raise Stop("There is already a site with that name")
        c["links"][n] = str(p)
    server.apply(c, server.able())
    return True

@word("proxy")
def proxy(w, a, x):
    n = config.clean(x[0]); m = re.fullmatch(r"(?:https?://)?(localhost|127\.0\.0\.1|\[::1\]):(\d{1,5})/?", x[1])
    if not n or not m: raise Stop("Use an address on this computer, for example http://localhost:5173")
    with config.change() as c:
        if n in projects.found(c): raise Stop("There is already a site with that name")
        c["proxies"][n] = f"http://{m[1]}:{m[2]}"
    server.apply(c, server.able())
    return True

@word("unlink")
def unlink(w, a, x):
    s = projects.site(config.load(), x[0])
    if not s["linked"]: raise Stop("It is in a parked folder. Move the folder away, or remove the site in the window")
    power.remove(x[0])
    return True

@word("remove")
def remove_(w, a, x):
    power.remove(x[0])
    return True

@word("secure", "unsecure")
def secure(w, a, x):
    power.option(x[0], "secure", w == "secure")
    return True

@word("server")
def server_(w, a, x):
    if x[1] not in ("caddy", "apache", "nginx"): raise Stop("caddy, apache or nginx?")
    if x[1] != "caddy" and not (BIN / {"apache": "httpd", "nginx": "nginx"}[x[1]]).exists(): raise Stop(f"{x[1].capitalize()} is not installed yet: ararya dev setup {x[1]}")
    power.option(x[0], "server", x[1])
    return True

@word("workspace")
def workspace_(w, a, x):
    return create.workspace(x[0], x[1], "--empty" not in a)

@word("open")
def browse(w, a, x):
    subprocess.Popen(["xdg-open", projects.url(projects.site(config.load(), x[0]), projects.ports80())], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return True
