#!/usr/bin/env python3
"""Secure Boot with keys of your own, one step after the other (sbctl does the work).
  secureboot.py look      where it stands (JSON); needs no password
  secureboot.py sign      makes the keys and signs what starts the computer. Changes nothing about how it starts
  secureboot.py enroll    gives the keys to the firmware, next to those of Microsoft and of the maker. Only in setup mode
  secureboot.py check     looks again whether everything is signed
sign, enroll and check ask for the password (pkexec). A kernel that comes with an update is signed by the hook of sbctl."""
import hashlib, json, os, re, shutil, subprocess, sys, time
from pathlib import Path

SYS = Path(os.environ.get("ARARYA_ROOT_DIR") or "/")
VARS, KEPT = SYS / "sys/firmware/efi/efivars", SYS / "var/lib/ararya/secureboot.json"
GLOBAL, IMAGES = "8be4df61-93ca-11d2-aa0d-00e098032b8c", "d719b2cb-3d3a-4596-a3bc-dad00e67656f"


def var(name, guid=GLOBAL):
    """what the firmware keeps under a name, without the four bytes in front"""
    try: return (VARS / f"{name}-{guid}").read_bytes()[4:]
    except OSError: return b""
def flag(name): return var(name)[:1] == b"\1"
def mark(): return hashlib.sha256(var("PK")).hexdigest() if var("PK") else ""
def kept():
    try: d = json.loads(KEPT.read_text())
    except (OSError, ValueError): d = {}
    return d if isinstance(d, dict) else {}


def look():
    k = kept(); files = [f for f in k.get("files", []) if isinstance(f, dict)]; on, setup = flag("SecureBoot"), flag("SetupMode")
    have = shutil.which("sbctl") is not None; ready = bool(files) and all(f.get("ok") for f in files); ours = bool(k.get("mark")) and k["mark"] == mark() and not setup
    step = "none" if not VARS.is_dir() or not var("SetupMode") else "on" if on else "other" if not ours and not (SYS / "etc/pacman.conf").exists() else "install" if not have else "sign" if not ready else "enroll" if setup else "switch" if ours else "clear"
    windows = any("Windows Boot Manager" in p.read_bytes().decode("utf-16-le", "replace") for p in VARS.glob(f"Boot[0-9A-F][0-9A-F][0-9A-F][0-9A-F]-{GLOBAL}") if os.access(p, os.R_OK)) if VARS.is_dir() else False
    print(json.dumps({"step": step, "on": on, "setup": setup, "ours": ours, "have": have, "windows": windows, "files": files, "time": k.get("time", 0), "quirks": k.get("quirks", [])}))


# ---- as root
def sb(*a, quiet=False):
    r = subprocess.run(["sbctl", *a], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=300)
    if r.returncode and not quiet: sys.exit(((r.stderr or r.stdout).strip().split("\n") or [""])[-1][:300] or "sbctl did not work")
    return r.stdout
def parsed(text, kind):
    """the JSON in what sbctl says, also with words around it"""
    for m in re.finditer(r"^\s*[\[{]", text, re.M):
        try: d, _ = json.JSONDecoder().raw_decode(text[m.start():].lstrip())
        except ValueError: continue
        if isinstance(d, kind): return d
    return None


def esps():
    """where the firmware finds what it starts"""
    out = [SYS / d for d in ("boot", "efi", "boot/efi") if (SYS / d / "EFI").is_dir()]
    return [d for d in out if not any(d != o and o in d.parents for o in out)]
def program(p):
    try:
        with p.open("rb") as f: return f.read(2) == b"MZ"
    except OSError: return False
def starts():
    """every program that can start this computer, but not those of Microsoft: they have a signature that counts already"""
    out = []
    for top in {*esps(), SYS / "boot"}:
        for p in top.rglob("*"):
            if p.is_symlink() or not p.is_file(): continue
            if any(x.lower() == "microsoft" for x in p.relative_to(top).parts): continue
            if not (p.suffix.lower() == ".efi" or p.name.startswith("vmlinuz")) or not program(p): continue
            if p.name.lower() in ("bootx64.efi", "bootmgfw.efi") and b"Microsoft Windows Production" in p.read_bytes(): continue      # the copy Windows makes
            out.append(p)
    return sorted(set(out))


def keep(**more):
    d = kept() | more; KEPT.parent.mkdir(parents=True, exist_ok=True)
    new = KEPT.with_name(KEPT.name + ".new"); new.write_text(json.dumps(d)); new.chmod(0o644); new.replace(KEPT)
def verify():
    files = starts()
    if not files: sys.exit("Nothing was found that starts this computer. Is /boot mounted?")
    good = {f["file_name"]: f.get("is_signed") == 1 for f in parsed(sb("verify", "--json", *map(str, files)), list) or [] if isinstance(f, dict) and "file_name" in f}
    rows = [{"name": "/" + str(p.relative_to(SYS)), "ok": good.get(str(p), False)} for p in files]
    keep(files=rows, time=int(time.time())); return all(r["ok"] for r in rows)
def sign():
    # keys that are there stay: sbctl does not make new ones over them
    sb("create-keys")
    for p in starts(): sb("sign", "--save", str(p))
    status = parsed(sb("status", "--json", quiet=True), dict) or {}
    keep(quirks=[{"name": str(q.get("name", "")), "link": str(q.get("link", ""))} for q in status.get("firmware_quirks") or [] if isinstance(q, dict)])
    if not verify(): sys.exit("Not everything could be signed. Leave Secure Boot off")
def enroll():
    if not flag("SetupMode"): sys.exit("The firmware is not in setup mode")
    sign()          # never with something unsigned: that would not start any more
    # the keys of Microsoft stay in it: graphics cards and Windows are signed with them. Those of the maker too, where the firmware tells them
    sb("enroll-keys", "--microsoft", *(["--firmware-builtin=db,KEK"] if var("dbDefault") and var("KEKDefault") else []))
    if flag("SetupMode") or not var("PK"): sys.exit("The firmware did not take the keys")
    keep(mark=mark())


try:
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "look": look()
    elif what in ("sign", "enroll", "check"):
        if os.geteuid() != 0 and SYS == Path("/"):
            sys.exit(subprocess.run(["pkexec", "python3", "-I", str(Path(__file__).resolve()), what]).returncode)
        if not shutil.which("sbctl"): sys.exit("sbctl is not installed")
        if what == "check": sys.exit(0 if verify() else "Something is not signed")
        {"sign": sign, "enroll": enroll}[what]()
    else: sys.exit(__doc__)
except (OSError, ValueError, KeyError, subprocess.SubprocessError) as e: sys.exit(f"{type(e).__name__}: {e}")
