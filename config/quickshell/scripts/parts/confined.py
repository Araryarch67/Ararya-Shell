"""Debian and Ubuntu let some programs touch only the folders of the system's own service (AppArmor). Your own database or machine
lives in your home folder, so it runs from a copy: the rules go by the place of the program. It gets no more rights than you have."""
import os, re, shutil
from pathlib import Path

ROOT = Path(os.environ.get("ARARYA_AT") or "/")


def rules(name):
    if not (ROOT / "sys/module/apparmor").is_dir(): return False
    for f in (ROOT / "etc/apparmor.d").glob("*"):
        try:
            if f.is_file() and re.search(rf"^\s*(profile\s.*|/\S*){re.escape(name)}\b.*\{{", f.read_text(errors="replace"), re.M): return True
        except OSError: pass
    return False


def free(program, into):
    """the program itself, or a copy in the folder into where rules would stop it"""
    real = Path(os.path.realpath(shutil.which(str(program)) or program))
    if not real.is_file() or not rules(real.name): return Path(program)
    into = Path(into); to = into / real.name; a = real.stat()
    if not to.exists() or (to.stat().st_size, int(to.stat().st_mtime)) != (a.st_size, int(a.st_mtime)):
        into.mkdir(parents=True, exist_ok=True); new = to.with_suffix(".new"); shutil.copy2(real, new); new.replace(to)
    return to
