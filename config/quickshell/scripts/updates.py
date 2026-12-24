#!/usr/bin/env python3
"""Updates waiting for this computer, and Arch news since the last one (JSON). Changes nothing."""
import calendar, email.utils, html, json, os, re, subprocess, time, urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path


def run(*cmd):
    try: return subprocess.run(cmd, capture_output=True, text=True, timeout=120, env=dict(os.environ, LC_ALL="C"))
    except (OSError, subprocess.TimeoutExpired): return None


out = {"error": "", "updates": [], "news": [], "download": 0, "restart": not Path("/usr/lib/modules", os.uname().release).is_dir(), "last": 0, "version": "0.0.0", "releases": [], "shellError": "", "checked": int(time.time())}
r = run("checkupdates", "--nocolor")
if r is None: out["error"] = "The package pacman-contrib is missing"
elif r.returncode not in (0, 2): out["error"] = "Could not reach the package servers"
else:
    for l in r.stdout.splitlines():
        m = re.match(r"(\S+) (\S+) -> (\S+)", l)
        if m: out["updates"].append({"name": m[1], "old": m[2], "new": m[3], "size": 0, "repo": ""})
    db = os.environ.get("CHECKUPDATES_DB") or f"{os.environ.get('TMPDIR', '/tmp')}/checkup-db-{os.getuid()}"
    s = run("pacman", "-Sup", "--dbpath", db, "--print-format", "%n %s %r") if out["updates"] else None
    more = {f[0]: (int(f[1]), f[2]) for f in (l.split() for l in (s.stdout if s else "").splitlines()) if len(f) == 3 and f[1].isdigit()}
    for u in out["updates"]: u["size"], u["repo"] = more.get(u["name"], (0, ""))
    out["download"] = sum(v[0] for v in more.values())
try:
    for l in Path("/var/log/pacman.log").read_text(errors="replace").splitlines():
        if "starting full system upgrade" in l: when = l[1:].split("]")[0]
    out["last"] = int(time.mktime(time.strptime(when[:19], "%Y-%m-%dT%H:%M:%S")))
except (OSError, NameError, ValueError): pass
try:
    with urllib.request.urlopen("https://archlinux.org/feeds/news/", timeout=15) as f: feed = ET.fromstring(f.read(2_000_000))
    for i in list(feed.iter("item"))[:5]:
        at = int(email.utils.parsedate_to_datetime(i.findtext("pubDate")).timestamp())
        words = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", i.findtext("description") or ""))).strip()
        out["news"].append({"title": i.findtext("title"), "link": i.findtext("link"), "time": at, "text": re.sub(r" ([.,;:)])", r"\1", words)[:600], "fresh": at > out["last"]})
except (OSError, ET.ParseError, TypeError, ValueError): pass

# versions of the shell itself, newest first
number = lambda v: tuple(int(x) for x in v.split("."))
try: out["version"] = (Path(__file__).parent.parent / "VERSION").read_text().strip()
except OSError: pass
try:
    ask = urllib.request.Request(os.environ.get("ARARYA_RELEASES", "https://api.github.com/repos/Araryarch67/Ararya-Shell/releases?per_page=10"), headers={"User-Agent": "Ararya-Shell", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(ask, timeout=15) as f: found = json.loads(f.read(2_000_000))
    for r in found:
        v = str(r.get("tag_name", "")).removeprefix("v")
        if r.get("draft") or r.get("prerelease") or not re.fullmatch(r"\d+\.\d+\.\d+", v): continue
        out["releases"].append({"version": v, "time": calendar.timegm(time.strptime(r["published_at"], "%Y-%m-%dT%H:%M:%SZ")), "notes": (r.get("body") or "").replace("\r", "").strip()[:4000]})
    out["releases"].sort(key=lambda r: number(r["version"]), reverse=True)
except (OSError, ValueError, TypeError, AttributeError, KeyError): out["shellError"] = "Could not ask GitHub for new versions"
print(json.dumps(out))
