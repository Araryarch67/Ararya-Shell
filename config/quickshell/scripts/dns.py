#!/usr/bin/env python3
"""Who finds the addresses of websites, for Ararya Shell Settings.
  dns.py state           what is in use, and what there is to choose from (JSON)
  dns.py test            asks each of them, one JSON line for each, and finds out whether the provider answers in their place
  dns.py use ID          cloudflare, quad9, google, adguard, mullvad, or automatic; asks for the password with pkexec
  dns.py use ADDRESS...  servers of your own, the plain way
Encrypted where systemd-resolved is there. When names are not found afterwards, everything goes back by itself."""
import json, os, socket, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.net import ask, system

LIST = [{"id": "cloudflare", "name": "Cloudflare", "note": "Fast, keeps little", "icon": "bolt", "servers": ["1.1.1.1", "1.0.0.1", "2606:4700:4700::1111"], "tls": "cloudflare-dns.com"},
    {"id": "quad9", "name": "Quad9", "note": "Blocks known harmful sites", "icon": "shield", "servers": ["9.9.9.9", "149.112.112.112", "2620:fe::fe"], "tls": "dns.quad9.net"},
    {"id": "google", "name": "Google", "note": "Fast almost everywhere", "icon": "public", "servers": ["8.8.8.8", "8.8.4.4", "2001:4860:4860::8888"], "tls": "dns.google"},
    {"id": "adguard", "name": "AdGuard", "note": "Blocks ads and trackers in all apps", "icon": "block", "servers": ["94.140.14.14", "94.140.15.15", "2a10:50c0::ad1:ff"], "tls": "dns.adguard-dns.com"},
    {"id": "mullvad", "name": "Mullvad", "note": "Keeps nothing. Only encrypted", "icon": "visibility_off", "servers": ["194.242.2.2", "2a07:e340::2"], "tls": "dns.mullvad.net"}]
NAMES = ("wikipedia.org", "github.com", "archlinux.org", "mozilla.org")
def say(**k): print(json.dumps(k, ensure_ascii=False), flush=True)


def state():
    n = system.now(); able = system.networkmanager() and not system.fixed()
    return {"able": able, "why": "" if able else "On NixOS this belongs in your configuration: services.resolved" if system.fixed() else "This needs NetworkManager", "encrypts": system.resolved(), "now": n["id"] if n else "automatic", "safe": bool(n and n["tls"]), "servers": n["servers"] if n else [], "list": [{k: x[k] for k in ("id", "name", "note", "icon")} for x in LIST]}


def one(x, safe):
    """the middle of a few answers, in seconds"""
    took = []
    try:
        if safe:
            c = ask.Safe(x["servers"][0], x["tls"]); c.ask(NAMES[0]); took = [t for t in map(c.ask, NAMES) if t]; c.close()
        else: ask.plain(x["servers"][0], NAMES[0]); took = [t for n in NAMES if (t := ask.plain(x["servers"][0], n))]
    except OSError: pass
    return sorted(took)[len(took) // 2] if took else None


def test():
    safe = system.resolved()
    with ThreadPoolExecutor(8) as p:
        stolen = p.submit(ask.stolen)
        for x, t in zip(LIST, p.map(lambda x: one(x, safe), LIST)): say(id=x["id"], ms=round(t * 1000) if t else None)
        say(done={"stolen": stolen.result(), "encrypts": safe})


def choice(a):
    """what to write for this choice, tried before anything changes"""
    x = next((x for x in LIST if x["id"] == a[0]), None); safe = system.resolved() and bool(x)
    if not x:
        l = [ask.address(t) for t in a]; x = {"id": "own", "name": "Your own server", "servers": l, "tls": ""}
        if ask.stolen(): raise system.Bad("Your provider answers all plain DNS itself, so a server of your own would never be asked. The ones in the list are encrypted and get through")
    elif not safe and ask.stolen(): raise system.Bad("Your provider answers all plain DNS itself. Only encrypted DNS gets through, and that needs systemd-resolved")
    if not one(x, safe): raise system.Bad(f"{x['name']} does not answer from here. Nothing was changed")
    try:
        with socket.socket(socket.AF_INET6, socket.SOCK_DGRAM) as t: t.connect(("2606:4700:4700::1111", 53)); six = True
    except OSError: six = False
    return {"id": x["id"], "name": x["name"], "servers": [s for s in x["servers"] if six or ":" not in s] or x["servers"]} | {"tls": x["tls"] if safe else ""}


def as_root(*a):
    r = subprocess.run([*(os.environ.get("ARARYA_ROOT") or "pkexec").split(), sys.executable, "-I", str(Path(__file__).resolve()), *a], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if r.returncode in (126, 127): raise system.Bad("Nothing was changed")
    if r.returncode: raise system.Bad((r.stderr.strip().splitlines() or ["That did not work"])[-1])


def main():
    what, *a = sys.argv[1:] or ["state"]
    try:
        if what == "state": say(**state())
        elif what == "test": test()
        elif what == "use" and a: as_root("write", "null" if a == ["automatic"] else json.dumps(choice(a))); say(ok=True, **state())
        elif what == "write" and len(a) == 1:
            c = json.loads(a[0])
            if c is None: return system.automatic()
            # from here on as root: only plain values get into the files
            if not (all(isinstance(c[k], str) and "\n" not in c[k] for k in ("id", "name", "tls")) and c["tls"] in ("", *(x["tls"] for x in LIST))): raise system.Bad("That is not a DNS server")
            system.use({"id": c["id"], "name": c["name"], "servers": [ask.address(s) for s in c["servers"]], "tls": c["tls"]})
        else: sys.exit(__doc__)
    except (system.Bad, ValueError, OSError) as e:
        if what == "write": sys.exit(str(e))
        say(error=str(e)); sys.exit(1)


if __name__ == "__main__": main()
