"""Where each distribution keeps its servers, where the list of all of them is, and which file is good for measuring."""
import email.utils, json, os, platform, re, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from . import measure

ROOT = Path(os.environ.get("ARARYA_AT") or "/")
LISTS = os.environ.get("ARARYA_LISTS")          # for tests
class Bad(Exception): pass


def read(p):
    try: return Path(p).read_text(errors="replace")
    except OSError: return ""
def system(): return {k: v.strip("\"'") for k, v in re.findall(r"^(\w+)=(.*)$", read(ROOT / "etc/os-release"), re.M)}
def good(u):
    if not re.fullmatch(r"https?://[A-Za-z0-9.-]+(:\d{1,5})?(/[A-Za-z0-9._~-]+)*/?", u) or "/.." in u: raise Bad("That is not the address of a server")
    return u.rstrip("/") + "/"
def put(p, text):
    p = Path(os.path.realpath(p)); new = p.with_name(p.name + ".ararya"); new.write_text(text); new.chmod(0o644)
    with new.open() as f: os.fsync(f.fileno())
    new.replace(p)


class Family:
    """now(): the servers in use, best first, each ending with /. others(): all there are. sample(u): a file that is there"""
    def again(self): return ""               # what else changes the list
    def fresh(self, u, than): return True    # does it have what the one in use has?
    def kept(self): f = self.file(); return f.with_name(f.name + ".before-ararya")
    def write(self, u):
        old = read(self.file())
        if not old: raise Bad("The list of servers could not be read")
        new = self.changed(old, u)
        if new == old: return
        put(self.kept(), old); put(self.file(), new)
    def restore(self):
        old = read(self.kept())
        if not old: raise Bad("There is nothing to go back to")
        put(self.file(), old); self.kept().unlink()


class Arch(Family):
    LIST = "https://archlinux.org/mirrors/status/json/"
    LINE = re.compile(r"^\s*Server\s*=\s*(\S+?/)\$repo/os/\$arch/?\s*$", re.M)
    def file(self): return ROOT / "etc/pacman.d/mirrorlist"
    def now(self): return self.LINE.findall(read(self.file()))
    def others(self):
        try: l = json.loads(measure.text(LISTS or self.LIST))["urls"]
        except (OSError, ValueError, KeyError): l = []
        # only those that have everything, and not from yesterday
        got = [m["url"] for m in l if m.get("protocol") in ("https", "http" if LISTS else "https") and m.get("active") and m.get("completion_pct") == 1.0 and (m.get("delay") if m.get("delay") is not None else 9e9) < 6 * 3600]
        return got or [u for u in re.findall(r"^#?\s*Server\s*=\s*(https://\S+?/)\$repo", read(self.file()) + read(str(self.file()) + ".pacnew"), re.M)]
    def sample(self, u): return u + "extra/os/x86_64/extra.db"
    def changed(self, old, u):
        l = list(dict.fromkeys([u, *self.LINE.findall(old)]))
        return f"# Measured by Ararya Shell on {time.strftime('%Y-%m-%d')}. The list from before is in mirrorlist.before-ararya\n" + "".join(f"Server = {x}$repo/os/$arch\n" for x in l)
    def again(self): return "reflector" if (ROOT / "etc/systemd/system/timers.target.wants/reflector.timer").is_symlink() or (ROOT / "etc/systemd/system/multi-user.target.wants/reflector.service").is_symlink() else ""


class Swap(Family):
    """Lists where the address of a server is the beginning of longer lines"""
    def changed(self, old, u):
        was = self.now()
        return old.replace(was[0], u) if was else old


class Ubuntu(Swap):
    # what comes from security.ubuntu.com stays there: nobody has it earlier
    def file(self): return next((f for f in (ROOT / "etc/apt/sources.list.d/ubuntu.sources", ROOT / "etc/apt/sources.list") if self.found(read(f))), ROOT / "etc/apt/sources.list")
    def found(self, t): return [u.rstrip("/") + "/" for l in t.splitlines() if re.match(r"\s*(URIs:|deb\s)", l) for u in re.findall(r"https?://\S+", l) if "security." not in u and "ubuntu" in u]
    def now(self): return list(dict.fromkeys(self.found(read(self.file()))))
    def changed(self, old, u): was = self.now()[0].rstrip("/"); return re.sub(re.escape(was) + r"/?(?=\s|$)", u, old)
    def others(self):
        # what Ubuntu suggests is often only its own server, so also your country and a few that are well connected
        zone = os.path.realpath(ROOT / "etc/localtime").partition("zoneinfo/")[2]; own = re.search(rf"^([A-Z]{{2}})[A-Z,]*\t\S+\t{re.escape(zone)}(\t|$)", read(ROOT / "usr/share/zoneinfo/zone1970.tab"), re.M) if zone else None
        def one(n):
            try: return re.findall(r"^https?://\S+", measure.text(f"http://mirrors.ubuntu.com/{n}.txt"), re.M)
            except OSError: return []
        with ThreadPoolExecutor(8) as p: l = [u for x in p.map(one, dict.fromkeys(["mirrors", *([own[1]] if own else []), "SG", "US", "DE", "JP", "GB"])) for u in x]
        out = []
        for u in dict.fromkeys(l):
            try: out.append(good(u))
            except Bad: pass
        return out
    def sample(self, u): return u + f"dists/{system().get('VERSION_CODENAME')}/main/binary-amd64/Packages.gz"
    def stamp(self, u):
        try: return email.utils.parsedate_to_datetime(re.search(r"^Date: (.+)$", measure.text(u + f"dists/{system().get('VERSION_CODENAME')}-updates/InRelease", 4000), re.M)[1]).timestamp()
        except (OSError, TypeError, ValueError): return 0
    def fresh(self, u, than): return self.stamp(u) > self.stamp(than) - 86400


class Alpine(Swap):
    def file(self): return ROOT / "etc/apk/repositories"
    def lines(self): return re.findall(r"^(https?://\S+?/)((?:v[\d.]+|edge|latest-stable)/(?:main|community))\s*$", read(self.file()), re.M)
    def now(self): return list(dict.fromkeys(u for u, _ in self.lines()))
    def others(self):
        """the plain list only has http addresses, this one has both"""
        text = measure.text(LISTS or "https://mirrors.alpinelinux.org/mirrors.json"); out = []
        try: found = [u for m in json.loads(text) for u in m.get("urls", [])]
        except ValueError: found = text.split()
        for u in found:
            try: out += [good(u)] if u.startswith("https://") else []
            except Bad: pass
        return out
    def sample(self, u): return u + next((p for _, p in self.lines() if p.endswith("community")), self.lines()[0][1]) + f"/{platform.machine()}/APKINDEX.tar.gz"
    def stamp(self, u):
        try: return int(measure.text(u + "last-updated", 100).strip())
        except (OSError, ValueError): return 0
    def fresh(self, u, than): return self.stamp(u) > self.stamp(than) - 86400


class Void(Swap):
    """The files in /usr/share belong to the package, one of the same name in /etc wins"""
    def file(self):
        mine = sorted((ROOT / "etc/xbps.d").glob("*repository-main.conf")); return mine[0] if mine else ROOT / "etc/xbps.d/00-repository-main.conf"
    def text(self): return read(self.file()) or "".join(read(f) for f in sorted((ROOT / "usr/share/xbps.d").glob("*repository-main.conf")))
    def now(self): return re.findall(r"^repository=(https?://\S+?/)current\S*$", self.text(), re.M)[:1]
    def others(self): return [good(u) for u in dict.fromkeys(re.findall(r"https://[^\s\"'<>]+", measure.text(LISTS or "https://xmirror.voidlinux.org/raw/mirrors.lst")))]
    def sample(self, u):
        musl = "musl" in self.text(); return u + ("current/musl/x86_64-musl-repodata" if musl else "current/x86_64-repodata")
    def write(self, u):
        if not self.file().exists(): self.file().parent.mkdir(parents=True, exist_ok=True); put(self.file(), self.text())
        super().write(u)


def here():
    s = system(); who = s.get("ID", "")
    if who == "ubuntu": return Ubuntu()
    if who == "alpine": return Alpine()
    if who == "void": return Void()
    # its children use the servers of Arch for the most part. Manjaro has its own, in another shape
    if who == "arch" or "arch" in s.get("ID_LIKE", "").split(): f = Arch(); return f if f.now() else None
OWN = {"debian", "fedora", "rocky", "almalinux", "rhel", "centos", "nixos", "opensuse-tumbleweed", "opensuse-leap", "guix"}
def why():
    s = system(); n = s.get("NAME") or "This distribution"
    return f"{n} takes a server near you by itself, so there is nothing to choose" if s.get("ID") in OWN else f"The servers of {n} cannot be changed from here"
