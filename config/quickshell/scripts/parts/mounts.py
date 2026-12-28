"""What is mounted where. From findmnt, or from the kernel itself where that is missing (Guix System)."""
import os, re, shutil, subprocess
from pathlib import Path


def table():
    out = []
    for l in Path("/proc/self/mountinfo").read_text().splitlines():
        a, b = l.split(" - ", 1); a, b = a.split(), b.split(); plain = lambda s: re.sub(r"\\([0-7]{3})", lambda m: chr(int(m[1], 8)), s)
        out.append({"root": plain(a[3]), "at": plain(a[4]), "kind": b[0], "source": plain(b[1])})
    return out
def targets(path):
    """where this partition is open"""
    if shutil.which("findmnt"): return subprocess.run(["findmnt", "-rno", "TARGET", "--source", path], capture_output=True, text=True).stdout.splitlines()
    real = os.path.realpath(path); return [m["at"] for m in table() if m["source"].startswith("/") and os.path.realpath(m["source"]) == real]
def source(folder):
    """the partition a folder is on"""
    if shutil.which("findmnt"): return re.sub(r"\[.*\]$", "", subprocess.run(["findmnt", "-n", "-o", "SOURCE", "-T", str(folder)], capture_output=True, text=True).stdout.strip())
    p = os.path.realpath(folder); on = [m for m in table() if p == m["at"] or p.startswith(m["at"].rstrip("/") + "/")]
    return max(reversed(on), key=lambda m: len(m["at"]))["source"] if on else ""
