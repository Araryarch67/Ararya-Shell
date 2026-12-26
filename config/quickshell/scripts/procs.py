#!/usr/bin/env python3
"""What uses the processor, memory, graphics card, disks and network, and how the hardware does; one line of JSON every two seconds.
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


# ---- the hardware
def num(p, d=0):
    try: return int(text(p).strip())
    except ValueError: return d
def span(s): return [n for part in s.strip().split(",") if part for a, _, b in [part.partition("-")] for n in range(int(a), int(b or a) + 1)]
CPU = Path("/sys/devices/system/cpu")
EFF = set(span(text("/sys/devices/cpu_atom/cpus")))
SENSORS = {}
for h in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
    n = text(h / "name").strip()
    for t in sorted(h.glob("temp*_input"), key=lambda p: int(re.sub(r"\D", "", p.name))): SENSORS[t] = (n, text(str(t).replace("_input", "_label")).strip())
FANS = list(Path("/sys/class/hwmon").glob("hwmon*/fan*_input"))
PLACE = {"nvme": "SSD", "acpitz": "Mainboard", "k10temp": "Processor", "amdgpu": "Graphics", "spd5118": "Memory", "jc42": "Memory", "iwlwifi": "Wi-Fi", "mt7921": "Wi-Fi", "drivetemp": "Disk"}
def times():
    """per thread: busy and all ticks"""
    out = {}
    for l in text("/proc/stat").splitlines():
        m = re.match(r"cpu(\d+) (.+)", l)
        if m: v = [int(x) for x in m[2].split()][:8]; out[int(m[1])] = (sum(v) - v[3] - v[4], sum(v))
    return out
def traffic():
    net, disk = {}, {}
    for l in text("/proc/net/dev").splitlines()[2:]:
        n, _, v = l.partition(":"); n = n.strip(); v = v.split()
        if (Path("/sys/class/net") / n / "device").exists(): net[n] = (int(v[0]), int(v[8]))
    for l in text("/proc/diskstats").splitlines():
        f = l.split()
        if (Path("/sys/block") / f[2] / "device").exists(): disk[f[2]] = (int(f[5]) * 512, int(f[9]) * 512, int(f[12]))
    return net, disk
def pressure(what):
    m = re.search(r"some avg10=([\d.]+)", text(f"/proc/pressure/{what}")); return float(m[1]) if m else 0
def igpu():
    """Intel tells its clock, AMD also how busy it is (0 to 1) and its memory"""
    for c in sorted(Path("/sys/class/drm").glob("card[0-9]")):
        v = text(c / "device/vendor").strip()
        if v == "0x8086": return {"name": "Intel graphics", "mhz": num(c / "gt_act_freq_mhz") or num(c / "device/tile0/gt0/freq0/act_freq"), "top": num(c / "gt_RP0_freq_mhz") or num(c / "device/tile0/gt0/freq0/max_freq")}
        if v == "0x1002": return {"name": "AMD graphics", "mhz": 0, "top": 0, "use": num(c / "device/gpu_busy_percent") / 100, "mem": num(c / "device/mem_info_vram_used"), "of": num(c / "device/mem_info_vram_total")}
    return None
old_times, old_net, old_disk = {}, {}, {}
MODEL = re.sub(r"\s+", " ", re.sub(r"\(R\)|\(TM\)|CPU|@.*", "", (re.findall(r"model name\s*: (.+)", text("/proc/cpuinfo")) or [""])[0])).strip()
def hardware(dt):
    global old_times, old_net, old_disk
    now, (net, disk) = times(), traffic(); temps, core = [], {}
    for p, (n, label) in SENSORS.items():
        c = num(p) / 1000
        if not 0 < c < 130: continue
        if n == "coretemp":
            m = re.match(r"Core (\d+)", label)
            if m: core[int(m[1])] = c
            else: temps.append({"name": "Processor", "c": c})
        elif n in ("k10temp", "zenpower") and label not in ("Tctl", "Tdie", ""): continue
        elif n == "nvme" and label not in ("Composite", ""): continue
        else: temps.append({"name": next((w for k, w in PLACE.items() if n.startswith(k)), n), "c": c})
    cores = []
    for i, (busy, total) in sorted(now.items()):
        o = old_times.get(i, (busy, total)); t = CPU / f"cpu{i}/topology"; cid = num(t / "core_id")
        cores.append({"i": i, "use": max(0, min(1, (busy - o[0]) / max(1, total - o[1]))), "mhz": num(CPU / f"cpu{i}/cpufreq/scaling_cur_freq") // 1000, "core": cid, "kind": "E" if i in EFF else "P" if EFF else "", "temp": core.get(cid, 0)})
    m = {k: int(v) * 1024 for k, v in re.findall(r"(\w+):\s+(\d+) kB", text("/proc/meminfo"))}
    load = text("/proc/loadavg").split(); top = max((num(CPU / f"cpu{i}/cpufreq/cpuinfo_max_freq") for i in now), default=0) // 1000
    d = {"model": MODEL, "cores": cores, "top": top, "governor": text(CPU / "cpu0/cpufreq/energy_performance_preference").strip() or text(CPU / "cpu0/cpufreq/scaling_governor").strip(),
        "load": [float(x) for x in load[:3]], "tasks": int(load[3].split("/")[1]) if len(load) > 3 else 0, "up": float((text("/proc/uptime").split() or [0])[0]), "kernel": os.uname().release,
        "wait": {k: pressure(k) for k in ("cpu", "memory", "io")}, "temps": temps, "fans": [num(f) for f in FANS if num(f) > 0], "igpu": igpu(),
        "mem": {"total": m["MemTotal"], "free": m["MemFree"], "available": m["MemAvailable"], "cache": m["Cached"] + m["Buffers"] + m.get("SReclaimable", 0) - m["Shmem"], "shared": m["Shmem"], "kernel": m["SUnreclaim"] + m["KernelStack"] + m["PageTables"], "swap": m["SwapTotal"] - m["SwapFree"], "swapOf": m["SwapTotal"], "zram": int((text("/sys/block/zram0/mm_stat").split() + [0, 0, 0])[2]), "dirty": m["Dirty"]},
        "net": [{"name": n, "down": (v[0] - old_net.get(n, v)[0]) / dt, "up": (v[1] - old_net.get(n, v)[1]) / dt, "got": v[0], "sent": v[1], "on": text(f"/sys/class/net/{n}/operstate").strip() == "up", "speed": max(0, num(f"/sys/class/net/{n}/speed")) if text(f"/sys/class/net/{n}/operstate").strip() == "up" else 0, "wifi": Path(f"/sys/class/net/{n}/wireless").exists()} for n, v in net.items()],
        "disks": [{"name": n, "model": text(f"/sys/block/{n}/device/model").strip(), "read": (v[0] - old_disk.get(n, v)[0]) / dt, "write": (v[1] - old_disk.get(n, v)[1]) / dt, "busy": min(1, (v[2] - old_disk.get(n, v)[2]) / 1000 / dt), "size": num(f"/sys/block/{n}/size") * 512} for n, v in disk.items() if num(f"/sys/block/{n}/size")]}
    old_times, old_net, old_disk = now, net, disk
    return d
def moved(pid):
    """bytes a program read from and wrote to disks; only told about your own"""
    t = text(f"/proc/{pid}/io"); a, b = re.search(r"read_bytes: (\d+)", t), re.search(r"\nwrite_bytes: (\d+)", t)
    return (int(a[1]) if a else 0, int(b[1]) if b else 0)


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


def clock():
    """how fast the built-in graphics run now, as a part of their best. Half the time at a third of the speed is a sixth of what they can"""
    g = igpu() or {}; return min(1, g["mhz"] / g["top"]) if g.get("mhz") and g.get("top") else 1
gpu_every, pace = 0, clock()
while True:
    now, rows, seen = time.monotonic(), defaultdict(lambda: {"cpu": 0, "mem": 0, "gpu": 0, "soft": 0, "nv": 0, "read": 0, "write": 0, "threads": 0, "pids": [], "mine": True, "procs": []}), {}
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
        rw = moved(pid) if uid == ME else (0, 0)
        used, g = int(f[11]) + int(f[12]), gpus(pid) if uid == ME else 0
        seen[pid] = (used, g, f[19], rw)
        old = before.get(pid)
        if old and old[2] != f[19]: names.pop(pid, None); old = None
        r = rows[name(pid, comm)]
        shared = text(f"/proc/{d}/statm").split()
        mem = (int(shared[1]) - int(shared[2])) * PAGE if len(shared) > 2 else 0; cpu = 0
        r["mem"] += mem; r["threads"] += int(f[17])
        if old and at:
            cpu = (used - old[0]) / TICK / (now - at) / CORES; r["cpu"] += cpu
            r["read"] += max(0, rw[0] - old[3][0]) / (now - at); r["write"] += max(0, rw[1] - old[3][1]) / (now - at)
            r["soft"] += max(0, g - old[1]) / 1e9 / (now - at) * pace
        r["nv"] += per.get(pid, 0) / 100
        r["pids"].append(pid); r["mine"] &= uid == ME
        r["procs"].append({"pid": pid, "core": int(f[36]), "threads": int(f[17]), "nice": int(f[16]), "state": f[0], "cpu": cpu, "mem": mem, "age": 0 if not f[19].isdigit() else int(f[19]) / TICK})
    for p in [p for p in names if p not in seen]: del names[p]
    hard = hardware(max(0.1, now - at) if at else 1)
    for r in rows.values(): r["procs"] = sorted(r["procs"], key=lambda p: (-p["cpu"], -p["mem"]))[:6]
    if at:
        # two cards are two meters: an app shows the one it leans on most
        out = [dict(v, name=k, gpu=min(1, max(v["soft"], v["nv"])), on="" if max(v["soft"], v["nv"]) < 0.0005 else "NVIDIA" if v["nv"] > v["soft"] else "built-in") for k, v in rows.items()]
        if hard["igpu"] and "use" not in hard["igpu"]: hard["igpu"]["use"] = min(1, sum(r["soft"] for r in rows.values()))
        print(json.dumps({"apps": out, "card": card, "hard": hard}), flush=True)
    before, first, at = seen, not at, now
    beats = []
    for _ in range(2 if first else 8): time.sleep(0.25); beats.append(clock())
    pace = sum(beats) / len(beats)
