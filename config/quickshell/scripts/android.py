#!/usr/bin/env python3
"""Android for Ararya Emulator: Google's own emulator and images with the Play Store, which also run apps made for ARM phones.
  android.py list              versions, sizes and what is here already (JSON)
  android.py get API accept    downloads the emulator and one version; one JSON line per step. "accept" means you agreed to Google's terms
  android.py settle NAME       waits until Android is up and sets it up the first time (emu.py starts this)
Everything goes to ~/Android/Sdk, where Android Studio and Flutter look too, and is checked against Google's checksums."""
import contextlib, hashlib, json, os, re, shutil, signal, socket, subprocess, sys, tempfile, time, urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

HOME = Path.home()
REPO = os.environ.get("ARARYA_ANDROID_REPO", "https://dl.google.com/android/repository/")
IMAGES = "sys-img/google_apis_playstore/"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/android"
AVDS = Path(os.environ.get("ANDROID_AVD_HOME") or HOME / ".android/avd")
# 12 and 13 are left out: Google's images of those have no translator for ARM apps switched on
VERSIONS = {"37.2": ("Android 17", "The newest, for apps of today"), "36": ("Android 16", "One year older, and a smaller download"), "34": ("Android 14", "Smaller, and most apps know it well"), "30": ("Android 11", "Also runs old 32-bit ARM apps, which newer versions do not")}
GB = 1 << 30


class Stop(Exception): pass
def sdk():
    for k in ("ANDROID_HOME", "ANDROID_SDK_ROOT"):
        if os.environ.get(k) and Path(os.environ[k]).is_dir(): return Path(os.environ[k])
    return HOME / "Android/Sdk"
def image(api): return sdk() / f"system-images/android-{api}/google_apis_playstore/x86_64"
def here(api): return (image(api) / "system.img").is_file()
def adb(): return shutil.which("adb") or str(sdk() / "platform-tools/adb")
def number(v): return tuple(int(x) for x in re.findall(r"\d+", v))
def emulator():
    f = sdk() / "emulator/source.properties"
    m = re.search(r"Pkg\.Revision=([\d.]+)", f.read_text()) if f.is_file() and (sdk() / "emulator/emulator").is_file() else None
    return m[1] if m else ""


# ---- what Google offers
def page(name, fresh=False):
    f = CACHE / name.replace("/", "_")
    if fresh or not f.is_file() or time.time() - f.stat().st_mtime > 86400:
        try:
            with urllib.request.urlopen(urllib.request.Request(REPO + name, headers={"User-Agent": "Ararya-Shell"}), timeout=20) as r: got = r.read(20_000_000)
            ET.fromstring(got); CACHE.mkdir(parents=True, exist_ok=True); t = f.with_name(f.name + ".new"); t.write_bytes(got); t.replace(f)
        except (OSError, ET.ParseError):
            if not f.is_file(): raise Stop("Google could not be reached. Is the internet working?")
    return ET.parse(f).getroot()
def find(root, path, base):
    best = None
    for p in root.iter("remotePackage"):
        ch = p.find("channelRef")
        if p.get("path") != path or ch is not None and ch.get("ref") != "channel-0": continue
        rev = tuple(int(x.text) for x in p.find("revision") if (x.text or "").strip().isdigit())
        for a in p.iter("archive"):
            if (a.findtext("host-os") or "linux") != "linux" or (a.findtext("host-arch") or "x64") != "x64": continue
            c = a.find("complete"); url = c.findtext("url")
            if not re.fullmatch(r"[\w.-]+\.zip", url or ""): continue
            one = dict(url=base + url, size=int(c.findtext("size")), sha1=c.findtext("checksum").strip(), rev=rev, needs=[tuple(int(x.text) for x in d.find("min-revision")) for d in p.iter("dependency") if d.get("path") == "emulator" and d.find("min-revision") is not None])
            if best is None or rev > best["rev"]: best = one
    return best
def offers(fresh=False):
    tools, imgs = page("repository2-3.xml", fresh), page(IMAGES + "sys-img2-3.xml", fresh)
    return {"emulator": find(tools, "emulator", ""), "platform-tools": find(tools, "platform-tools", ""), **{v: find(imgs, f"system-images;android-{v};google_apis_playstore;x86_64", IMAGES) for v in VERSIONS}}
def lacking(api, o):
    out = []
    if not emulator(): out.append("emulator")
    if not (sdk() / "platform-tools/adb").is_file(): out.append("platform-tools")
    if not here(api): out.append(api)
    if any(not o.get(x) for x in out): raise Stop("Google does not offer this version any more")
    return out
def listing():
    import gpu; cs = gpu.cards(); out = dict(sdk=str(sdk()), versions=[], error="", cards=["main", "nvidia"] if len(cs) > 1 and any(c["driver"] == "nvidia" for c in cs) else [])
    try: o = offers()
    except Stop as e: o = {}; out["error"] = str(e)
    for v, (name, note) in VERSIONS.items():
        with contextlib.suppress(Stop):
            l = [x for x in (lacking(v, o) if o else ([] if here(v) and emulator() else ["?"]))]
            if l != ["?"]: out["versions"].append(dict(id=v, name=name, note=note, have=here(v), size=sum(o[x]["size"] for x in l)))
    return out


def tell(**k): print(json.dumps(k), flush=True)
def fetch(what, words, base, total):
    """Goes on where it stopped, and keeps the file only when the checksum is right."""
    CACHE.mkdir(parents=True, exist_ok=True); f = CACHE / (what["sha1"] + ".zip"); last = 0
    for turn in range(2):
        have = f.stat().st_size if f.exists() else 0
        if have > what["size"]: f.unlink(); have = 0
        if have < what["size"]:
            q = urllib.request.Request(REPO + what["url"], headers={"User-Agent": "Ararya-Shell", **({"Range": f"bytes={have}-"} if have else {})})
            try:
                with urllib.request.urlopen(q, timeout=30) as r:
                    if have and r.status != 206: have = 0
                    with open(f, "ab" if have else "wb") as out:
                        while b := r.read(1 << 18):
                            out.write(b); have += len(b)
                            if time.time() - last > .4: last = time.time(); tell(word=words, got=base + have, total=total)
            except OSError: raise Stop("The download stopped. Try again, it goes on from here")
        h = hashlib.sha1()
        with open(f, "rb") as r:
            while b := r.read(1 << 20): h.update(b)
        if h.hexdigest() == what["sha1"]: return f
        f.unlink()                        # broken: once more from the start
    raise Stop("The file is not what Google says it is, so it was not used")
def unpack(f, to, inner):
    to.parent.mkdir(parents=True, exist_ok=True); tmp = Path(tempfile.mkdtemp(prefix=".ararya-", dir=to.parent))
    try:
        if subprocess.run(["bsdtar", "-xf", str(f), "-C", str(tmp)], capture_output=True).returncode or not (tmp / inner).is_dir(): raise Stop("It could not be unpacked. Is the disk full?")
        if to.exists(): to.rename(tmp / "old")      # only something incomplete gets here
        (tmp / inner).rename(to)
    finally: shutil.rmtree(tmp, ignore_errors=True)
def get(api, yes):
    if api not in VERSIONS: raise Stop("There is no such version")
    if yes != "accept": raise Stop("Google asks you to accept the terms of the Android SDK first")
    o = offers(True); l = lacking(api, o)
    if emulator() and any(number(emulator()) < n for n in (o[api] or {}).get("needs", [])): raise Stop("The Android emulator you have is too old for this. Update it in the SDK manager of Android Studio")
    total = sum(o[x]["size"] for x in l); at = sdk(); at.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(at).free < total * 5: raise Stop(f"This needs {total * 5 / GB:.0f} GB of free room")
    base = 0
    for x in l:
        words = {"emulator": "Getting the emulator", "platform-tools": "Getting adb"}.get(x) or "Getting " + VERSIONS[x][0]
        f = fetch(o[x], words, base, total); base += o[x]["size"]; tell(word="Unpacking", got=base, total=total)
        unpack(f, image(x) if x in VERSIONS else at / x, "x86_64" if x in VERSIONS else x); f.unlink()
    (at / "platforms").mkdir(exist_ok=True)       # without this folder the emulator does not take it for an SDK


# ---- machines; E is emu.py
E = None
def tag(name): return re.sub(r"[^A-Za-z0-9._-]", "_", name)
def ini(name): return AVDS / (tag(name) + ".ini")
def config(name, m):
    f = E.ROOT / name / "avd/config.ini"; api = m["api"]
    new = {"avd.ini.encoding": "UTF-8", "AvdId": tag(name), "avd.ini.displayname": name, "abi.type": "x86_64", "hw.cpu.arch": "x86_64", "target": f"android-{api}",
        "image.sysdir.1": f"system-images/android-{api}/google_apis_playstore/x86_64/", "tag.id": "google_apis_playstore", "tag.display": "Google Play", "PlayStore.enabled": "true",
        "hw.cpu.ncore": m["cpus"], "hw.ramSize": m["ram"] * 1024, "vm.heapSize": 512, "disk.dataPartition.size": f"{m['disk']}G",
        "hw.gpu.enabled": "yes", "hw.gpu.mode": "host", "hw.keyboard": "yes", "hw.mainKeys": "no", "showDeviceFrame": "no", "hw.audioInput": "yes", "hw.camera.back": "virtualscene", "hw.camera.front": "emulated",
        "hw.sensors.orientation": "yes", "hw.gps": "yes", "hw.battery": "yes", "fastboot.forceColdBoot": "no", "fastboot.forceFastBoot": "yes"}
    new |= {"hw.lcd.width": 2560, "hw.lcd.height": 1600, "hw.lcd.density": 320, "hw.initialOrientation": "landscape"} if m.get("tablet") else {"hw.lcd.width": 1080, "hw.lcd.height": 2424, "hw.lcd.density": 420, "hw.initialOrientation": "portrait", "hw.device.manufacturer": "Google", "hw.device.name": "pixel_10"}      # the screen of a Pixel 10
    # the emulator adds lines of its own; those stay
    old = dict(l.split("=", 1) for l in f.read_text().splitlines() if "=" in l) if f.is_file() else {}
    f.parent.mkdir(exist_ok=True); t = f.with_suffix(".new"); t.write_text("".join(f"{k.strip()}={str(v).strip()}\n" for k, v in ({k.strip(): v for k, v in old.items()} | new).items())); t.replace(f)
    AVDS.mkdir(parents=True, exist_ok=True)
    ini(name).write_text(f"avd.ini.encoding=UTF-8\npath={f.parent}\ntarget=android-{api}\n")
def clean(m):
    api = str(m.get("api") or "36")
    if api not in VERSIONS: raise Stop("There is no such version")
    top = E.ram() // GB
    return dict(kind="android", api=api, tablet=bool(m.get("tablet")), ram=max(2, min(top - 2, int(m.get("ram", 4)))), cpus=max(1, min(os.cpu_count(), int(m.get("cpus", 4)))), disk=max(8, min(512, int(m.get("disk", 32)))),
        card=m.get("card") if m.get("card") in ("nvidia", "main") else "auto", gpu=False, games=False, full=False, iso="", share="", net=True, fresh=bool(m.get("fresh", True)))
def create(name, m):
    m = clean(m); E.fit(name)
    if not here(m["api"]) or not emulator(): raise Stop("Download this version of Android first")
    if ini(name).exists(): raise Stop("Android Studio has a device with that name already")
    at = E.ROOT / name; at.mkdir(parents=True)
    try: subprocess.run(["chattr", "+C", str(at)], capture_output=True); config(name, m); E.write(name, m)
    except OSError as e: shutil.rmtree(at); ini(name).unlink(missing_ok=True); raise Stop(f"Could not make it: {e}")
def alive(name):
    with contextlib.suppress(OSError, ValueError):
        pid = int((E.RUN / name / "pid").read_text())
        if b"\0-avd\0" + tag(name).encode() + b"\0" in Path(f"/proc/{pid}/cmdline").read_bytes(): return pid
    return 0
def serial(name): return "emulator-" + E.text(E.RUN / name / "port", "0")
def call(name, *a, t=15):
    try: r = subprocess.run([adb(), "-s", serial(name), *a], capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL); return r.returncode, (r.stdout + r.stderr).strip()
    except (OSError, subprocess.TimeoutExpired): return 1, "adb does not answer"
def row(name, m):
    on = bool(alive(name)); d = E.RUN / name; used = 0
    for f in (E.ROOT / name / "avd").rglob("*"):
        with contextlib.suppress(OSError): used += f.stat().st_blocks * 512 if f.is_file() else 0
    return m | dict(name=name, on=on, paused=on and (d / "paused").exists(), booted=on and (d / "booted").exists(), serial=serial(name) if on else "", version=VERSIONS.get(m["api"], ("Android",))[0], saves=E.saves(name, "avd"), shared=False, used=used)
def port():
    for p in range(5554, 5586, 2):        # adb looks at these by itself
        with socket.socket() as a, socket.socket() as b:
            try: a.bind(("127.0.0.1", p)); b.bind(("127.0.0.1", p + 1)); return p
            except OSError: pass
    raise Stop("Too many Android machines are running")
def start(name):
    import gpu; m = clean(E.read(name))
    if m["card"] == "nvidia" and not any(c["driver"] == "nvidia" for c in gpu.cards()): m["card"] = "auto"      # set aside for another machine
    if alive(name): raise Stop("It is already running")
    if not here(m["api"]) or not emulator(): raise Stop("Its version of Android is gone from " + str(sdk()) + ". Make a new Android machine to download it again")
    if not os.access("/dev/kvm", os.R_OK | os.W_OK): raise Stop("Virtualization is off. Turn on VT-x or SVM in the BIOS")
    if m["ram"] * GB > E.free() - GB // 2: raise Stop(f"It wants {m['ram']} GB of memory and {E.free() / GB:.1f} GB is free. Close something, or give it less")
    config(name, m); run = E.RUN / name; shutil.rmtree(run, ignore_errors=True); run.mkdir(parents=True, mode=0o700)
    # the server makes the key first, so Android trusts this computer from the start and never asks
    with contextlib.suppress(OSError, subprocess.TimeoutExpired): subprocess.run([adb(), "start-server"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
    p = port(); door = p + 3000; (run / "port").write_text(str(p)); log = open(run / "log", "w")
    env = os.environ | {"ANDROID_HOME": str(sdk()), "ANDROID_SDK_ROOT": str(sdk()), "ANDROID_AVD_HOME": str(AVDS), "QT_QPA_PLATFORM": "xcb"}      # its own Qt knows only X11
    for k in ("QT_PLUGIN_PATH", "QT_QPA_PLATFORMTHEME", "QT_STYLE_OVERRIDE"): env.pop(k, None)
    if m["card"] != "auto": env |= gpu.env(m["card"])
    q = subprocess.Popen([str(sdk() / "emulator/emulator"), "-avd", tag(name), "-port", str(p), "-gpu", "host", "-grpc", str(door), "-grpc-use-token", "-no-metrics"], stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True, env=env)
    (run / "pid").write_text(str(q.pid)); t = time.time()
    while time.time() - t < 40:
        if q.poll() is not None:
            said = [l for l in E.text(run / "log").splitlines() if re.search(r"ERROR|FATAL|PANIC", l)] or E.text(run / "log").splitlines()
            raise Stop("It did not start: " + re.sub(r"^(ERROR|FATAL|PANIC)\s*[|:]\s*", "", said[-1] if said else "no reason given")[:220])
        with contextlib.suppress(OSError):
            socket.create_connection(("127.0.0.1", p), 1).close(); break
        time.sleep(.3)
    else: q.kill(); raise Stop("It did not answer in time")
    subprocess.Popen(["python3", "-I", __file__, "settle", name], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def settle(name):
    t = time.time()
    while time.time() - t < 400:
        if not alive(name): return
        if call(name, "shell", "getprop", "sys.boot_completed", t=5)[1] == "1": break
        time.sleep(1.5)
    else: return
    m = E.read(name)
    if m.get("fresh", True):
        for s in (("secure", "show_ime_with_hard_keyboard", "0"), ("global", "stay_on_while_plugged_in", "7"), ("system", "screen_off_timeout", "1800000")): call(name, "shell", "settings", "put", *s)
        E.write(name, m | {"fresh": False})
    (E.RUN / name / "booted").touch()
    subprocess.run(["notify-send", "-a", "Ararya Emulator", f"{name} is ready", f"adb knows it as {serial(name)}"], capture_output=True)
def handle(what, name, more):
    m = E.read(name)
    def off():
        if alive(name): raise Stop("Shut the machine down first")
    if what == "start": start(name)
    elif what == "set": off(); m = clean(m | json.loads(more)) | {"disk": m["disk"], "api": m["api"]}; config(name, m); E.write(name, m)
    elif what == "stop":
        if call(name, "emu", "kill", t=30)[0]: raise Stop("It does not answer. Hold to cut the power")
    elif what == "kill":
        if alive(name): os.kill(alive(name), signal.SIGKILL)
    elif what in ("pause", "resume"):
        if call(name, "emu", "avd", what)[0]: raise Stop("It does not answer")
        f = E.RUN / name / "paused"; f.touch() if what == "pause" else f.unlink(missing_ok=True)
    elif what == "reset":
        (E.RUN / name / "booted").unlink(missing_ok=True); call(name, "reboot")
        subprocess.Popen(["sh", "-c", 'sleep 8; exec python3 -I "$0" settle "$1"', __file__, name], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    elif what == "apk":
        if not alive(name): raise Stop("Start it first")
        code, said = call(name, "install", "-r", more, t=300)
        if code or "Failure" in said:
            why = re.search(r"INSTALL_\w+", said)
            raise Stop({"INSTALL_FAILED_NO_MATCHING_ABIS": "This app is for another kind of processor. Android 11 also takes old 32-bit ARM apps", "INSTALL_FAILED_OLDER_SDK": "This app needs a newer Android"}.get(why[0] if why else "", "It was not installed: " + (why[0] if why else said.splitlines()[-1] if said else "no reason given")[:200]))
    elif what == "rename": off(); E.fit(more); ini(name).unlink(missing_ok=True); (E.ROOT / name).rename(E.ROOT / more); config(more, m)
    elif what == "save":
        off(); at = E.ROOT / name / "saves" / str(int(time.time())); at.mkdir(parents=True)
        try: E.twin(E.ROOT / name / "avd", at / "avd")
        except (OSError, subprocess.CalledProcessError): shutil.rmtree(at); raise Stop("This disk can not keep copies without doubling the room they take")
    elif what == "back":
        off(); at = E.saved(name, more, "avd"); now = E.ROOT / name / "avd"; new = now.with_name("avd.new"); shutil.rmtree(new, ignore_errors=True)
        E.twin(at / "avd", new); shutil.rmtree(now); new.rename(now); config(name, m)
    elif what == "forget": shutil.rmtree(E.saved(name, more, "avd"))
    elif what == "trash": off(); subprocess.run(["gio", "trash", str(E.ROOT / name)], check=True, capture_output=True); ini(name).unlink(missing_ok=True)
    else: raise Stop("Android can not do that")


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent)); import emu as E
    a = (sys.argv[1:] + ["", "", ""])[:3]
    try:
        if a[0] == "list": print(json.dumps(listing()))
        elif a[0] == "get": get(a[1], a[2]); tell(done=True)
        elif a[0] == "settle": settle(a[1])
        else: sys.exit(__doc__)
    except (Stop, E.Stop, OSError, ValueError) as e: tell(error=str(e)); sys.exit(1)
