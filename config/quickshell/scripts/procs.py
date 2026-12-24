#!/usr/bin/env python3
"""What uses the processor, memory and graphics card; one line of JSON every two seconds.
Processes of one program are added up. The NVIDIA card is only asked while it is awake."""
import json, os, re, subprocess, time
from collections import defaultdict
from pathlib import Path

TICK, PAGE, CORES, ME = os.sysconf("SC_CLK_TCK"), os.sysconf("SC_PAGE_SIZE"), os.cpu_count(), os.getuid()
SELF, WRAP = os.getpid(), re.compile(r"^(python[\d.]*|node|electron\d*|java|bash|sh|perl|ruby|bun|deno)$")


def text(p):
    try:
        with open(p, "rb") as f: return f.read().decode(errors="replace")
    except OSError: return ""


def gpus(pid):
    """nanoseconds of graphics work, from the kernel (Intel and AMD)"""
    seen, total = set(), 0
    try: fds = os.listdir(f"/proc/{pid}/fdinfo")
    except OSError: return 0
    for fd in fds:
        try:
            if not os.readlink(f"/proc/{pid}/fd/{fd}").startswith("/dev/dri/"): continue
        except OSError: continue
        t = text(f"/proc/{pid}/fdinfo/{fd}"); c = re.search(r"drm-client-id:\s*(\d+)", t)
        if not c or c[1] in seen: continue
        seen.add(c[1]); total += sum(int(n) for n in re.findall(r"drm-engine-(?:render|gfx|compute)\w*:\s*(\d+) ns", t))
    return total


def nvidia():
    awake = any(text(d / "power/runtime_status").strip() == "active" for d in Path("/sys/bus/pci/drivers/nvidia").glob("0000:*")) if Path("/sys/bus/pci/drivers/nvidia").exists() else False
    if not awake: return None, {}
    def ask(*a):
        try: return subprocess.run(["nvidia-smi", *a], capture_output=True, text=True, timeout=4).stdout
        except (OSError, subprocess.TimeoutExpired): return ""
    m = re.match(r"(.+), (\d+), (\d+), (\d+), (\d+)", ask("--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu", "--format=csv,noheader,nounits"))
    per = {}
    for l in ask("pmon", "-c", "1", "-s", "u").splitlines():
        f = l.split()
        if len(f) > 3 and f[1].isdigit() and f[3].isdigit(): per[int(f[1])] = int(f[3])
    return ({"name": m[1].replace("NVIDIA ", "").replace("GeForce ", ""), "use": int(m[2]) / 100, "mem": int(m[3]) / 1024, "of": int(m[4]) / 1024, "temp": int(m[5])} if m else None), per


names, before, at = {}, {}, 0
def name(pid, comm):
    if pid in names: return names[pid]
    args = text(f"/proc/{pid}/cmdline").split("\0")
    try: exe = os.path.basename(os.readlink(f"/proc/{pid}/exe").removesuffix(" (deleted)"))
    except OSError: exe = os.path.basename(args[0].split(" ")[0]) if args[0].startswith("/") else ""
    n = exe or comm
    if WRAP.match(exe):
        script = next((a for a in args[1:] if a and not a.startswith("-")), "")
        if not comm.startswith(exe[:15]) and not exe.startswith(comm): n = comm
        elif script and "\n" not in script and len(script) < 200: n = f"{re.sub(r'[0-9.]+$', '', exe)}: {os.path.basename(script)}"
    names[pid] = n.lstrip(".-") or comm
    return names[pid]


gpu_every = 0
while True:
    now, rows, seen = time.monotonic(), defaultdict(lambda: {"cpu": 0, "mem": 0, "gpu": 0, "pids": [], "mine": True}), {}
    if gpu_every % 2 == 0: card, per = nvidia()
    gpu_every += 1
    for d in os.listdir("/proc"):
        if not d.isdigit(): continue
        pid, stat = int(d), text(f"/proc/{d}/stat")
        if not stat or pid == SELF: continue
        comm, f = stat[stat.index("(") + 1:stat.rindex(")")], stat[stat.rindex(")") + 2:].split()
        if int(f[1]) == 2 or pid == 2: continue                   # kernel threads
        try: uid = os.stat(f"/proc/{d}").st_uid
        except OSError: continue
        used, g = int(f[11]) + int(f[12]), gpus(pid) if uid == ME else 0
        seen[pid] = (used, g, f[19])
        old = before.get(pid)
        if old and old[2] != f[19]: names.pop(pid, None); old = None
        r = rows[name(pid, comm)]
        shared = text(f"/proc/{d}/statm").split()
        r["mem"] += (int(shared[1]) - int(shared[2])) * PAGE if len(shared) > 2 else 0
        if old and at:
            r["cpu"] += (used - old[0]) / TICK / (now - at) / CORES
            r["gpu"] += max(0, g - old[1]) / 1e9 / (now - at)
        r["gpu"] += per.get(pid, 0) / 100
        r["pids"].append(pid); r["mine"] &= uid == ME
    for p in [p for p in names if p not in seen]: del names[p]
    if at:
        out = [dict(v, name=k, gpu=min(1, v["gpu"])) for k, v in rows.items()]
        print(json.dumps({"apps": out, "card": card}), flush=True)
    before, first, at = seen, not at, now
    time.sleep(0.5 if first else 2)
