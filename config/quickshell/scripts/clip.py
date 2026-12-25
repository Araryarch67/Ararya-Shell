#!/usr/bin/env python3
"""Clipboard history. Lives in ~/.local/share/ararya/clipboard, readable only by its owner.
  clip.py store            keep what comes in on stdin (called by wl-paste --watch)
  clip.py copy|pin|delete ID,  clip.py clear (all but pinned)
What a password manager marks as secret is never kept."""
import fcntl, hashlib, json, os, subprocess, sys, time
from pathlib import Path

HERE = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "ararya/clipboard"
INDEX, KEEP, BIG, ROOM = HERE / "index.json", 200, 40_000_000, 300_000_000
MAGIC = {b"\x89PNG": "image/png", b"\xff\xd8\xff": "image/jpeg", b"GIF8": "image/gif", b"RIFF": "image/webp"}


def main():
    what, arg = sys.argv[1], (sys.argv[2:] or [""])[0]
    os.umask(0o077)
    HERE.mkdir(parents=True, exist_ok=True); HERE.chmod(0o700)
    data = sys.stdin.buffer.read(BIG + 1) if what == "store" else b""
    if what == "store" and (os.environ.get("CLIPBOARD_STATE") in ("sensitive", "clear", "nil") or not data.strip() or len(data) > BIG): return
    with open(HERE / ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try: items = json.loads(INDEX.read_text())
        except (OSError, ValueError): items = []
        if what == "store":
            kind = next((k for m, k in MAGIC.items() if data.startswith(m)), "")
            if not kind:
                try: text = data.decode()
                except UnicodeDecodeError: return
            key = hashlib.sha256(data).hexdigest()[:20]
            old = next((i for i in items if i["id"] == key), {})
            (HERE / key).write_bytes(data)
            entry = {"id": key, "kind": kind or "text", "size": len(data), "time": int(time.time()), "pin": old.get("pin", False),
                     "text": "" if kind else text.strip()[:600], "lines": 0 if kind else text.strip().count("\n") + 1}
            items = [entry] + [i for i in items if i["id"] != key]
        elif what == "copy":
            it = next(i for i in items if i["id"] == arg)
            with open(HERE / arg, "rb") as f:
                subprocess.run(["wl-copy", "--type", "text/plain;charset=utf-8" if it["kind"] == "text" else it["kind"]], stdin=f, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            items = [dict(it, time=int(time.time()))] + [i for i in items if i["id"] != arg]
        elif what == "pin": items = [dict(i, pin=not i["pin"]) if i["id"] == arg else i for i in items]
        elif what == "delete": items = [i for i in items if i["id"] != arg]
        elif what == "clear": items = [i for i in items if i["pin"]]
        loose = [i["id"] for i in items if not i["pin"]][KEEP:]
        # and not more than 300 MB of pictures
        used = 0
        for i in items:
            if not i["pin"]: used += i["size"]
            if not i["pin"] and used > ROOM and i is not items[0]: loose.append(i["id"])
        items = [i for i in items if i["id"] not in loose]
        new = HERE / ".index.new"
        new.write_text(json.dumps(items)); new.replace(INDEX)
        have = {i["id"] for i in items}
        for f in HERE.iterdir():
            if len(f.name) == 20 and f.name not in have: f.unlink()


main()
