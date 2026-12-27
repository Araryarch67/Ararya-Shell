"""The list of programs that were opened, changed by one at a time."""
import contextlib, fcntl, hashlib, json, re
import game
from .base import BOOK, ROOT

def book(): return game.table(BOOK)

@contextlib.contextmanager
def edit():
    ROOT.mkdir(parents=True, exist_ok=True)
    with open(ROOT / ".lock", "w") as l:
        fcntl.flock(l, fcntl.LOCK_EX); b = book(); yield b; game.write(BOOK, json.dumps(b, indent=1, ensure_ascii=False))

def slug(t): return re.sub(r"[^a-z0-9]+", "-", t.lower()).strip("-")[:40] or "program"
def known(p): return next((k for k, g in book().items() if g.get("exe") == str(p)), "")
def key(p): return known(p) or slug(p.stem) + "-" + hashlib.sha1(str(p).encode()).hexdigest()[:6]
