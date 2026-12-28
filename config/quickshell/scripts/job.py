#!/usr/bin/env python3
"""Installs and updates without a terminal. A job goes on when the window closes or the shell restarts, one after the other.
  job.py start JSON        {title, cmd, dir, tag, only, ask, plain}: only = programs that may run as root, plain = nothing may, ask = also ask what pacman always asks
  job.py watch             the jobs, as JSON, whenever something changes
  job.py answer ID TEXT    to what a program asked
  job.py stop ID | clear ID
What needs root goes through asroot/helper.py, started with pkexec: one password for each job, in the shell's own dialog."""
import array, fcntl, json, os, pty, re, select, signal, socket, struct, subprocess, sys, termios, threading, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-jobs"
ESC = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b[()][A-Z0-9]|\x1b[=>78cM]|[\x00-\x08\x0b\x0c\x0e-\x1f]")
BAR = re.compile(r"\[[#\-\sCco.=>]{4,}\]\s*(\d+)%|^\s*[#=O\-\s]*\s(\d+(?:\.\d+)?)%\s*$")
STEP = re.compile(r"^\(\s*(\d+)/(\d+)\)\s+(.+?)(?:\s{2,}.*|\s*\[.*|\.\.\.)?$")
YES = re.compile(r"\[(Y/n|y/N|Y\|n|y\|N|yes/no)\][\s:?]*$", re.I)
SURE = re.compile(r"Proceed with (installation|download)\? \[Y/n\]\s*$")
# what went wrong, for people who do not read the output of pacman, and what the window can do about it
WHY = [(r"unable to lock database", "Another program is installing something. If nothing is, press Repair", "unlock"),
       (r"unknown trust|invalid or corrupted package|required key missing|signature from .* is (invalid|marginal)|keyring is not writable", "The signatures of the packages could not be checked. Repair gets the newest keys first", "keys"),
       (r"not enough free disk space|no space left on device", "The disk is full. Make some room, then try again", "clean"),
       (r"could not resolve host|temporary failure in name resolution|network is unreachable|failed to synchronize all databases", "The servers could not be reached. Is the internet on?", ""),
       (r"failed retrieving file|failed to retrieve some files|returned error: 404|target not found", "The list of packages is too old for this. Update first, then try again", "arch"),
       (r"conflicting files|exists in filesystem", "A file that belongs to no package is in the way. Details shows which one", ""),
       (r"breaks dependency|could not satisfy dependencies|unresolvable package conflicts", "Some packages do not fit together right now. This often solves itself within a day", ""),
       (r"a failure occurred in (build|prepare|package|check)|failed to build", "It could not be built on this computer. Its page on the AUR may say why", "")]
def why(lines):
    text = "\n".join(l for l in lines[-80:] if not l.startswith("# "))
    return next(((w, f) for r, w, f in WHY if re.search(r, text, re.I)), None)
DOING = ("installing", "upgrading", "reinstalling", "downgrading", "removing")


class Job:
    def __init__(s, d):
        s.d = d; s.id = f"{time.time_ns():x}"; s.lines = []; s.part = ""; s.fresh = True; s.child = s.root = s.master = None; s.stopped = s.refused = False; s.lock = threading.RLock(); s.turn = threading.Lock(); s.wrote = 0
        s.s = {"id": s.id, "title": str(d["title"]), "tag": d.get("tag", ""), "state": "waiting", "doing": "Waiting for the one before it", "part": -1, "ask": None, "sure": False, "fix": "", "time": time.time(), "end": 0, "code": 0}
    def put(s, now=True, **k):
        with s.lock:
            s.s.update(k)
            if not now and time.time() - s.wrote < 0.2: s.late = True; return
            s.late = False; s.wrote = time.time(); t = DIR / f"{s.id}.new"; t.write_text(json.dumps(s.s | {"log": s.lines[-400:], "job": s.d})); t.replace(DIR / f"{s.id}.json")

    # ---- what the program prints
    def line(s, t, soft):
        t = ESC.sub("", t).rstrip(); e, s.echo = s.echo, None
        if not t.strip() or t.strip() == e: return
        step, bar = STEP.match(t.strip()), BAR.search(t)
        if step:
            n, of, what = int(step[1]), int(step[2]), step[3]; s.s["doing"] = what[0].upper() + what[1:]; s.s["part"] = (n - (0 if not bar else 1 - float(bar[1] or bar[2]) / 100)) / max(1, of)
            if s.busy and what.split()[0] in DOING: s.s["sure"] = True           # half of an upgrade is worse than waiting
        elif bar:
            f = t.split(); s.s["part"] = float(bar[1] or bar[2]) / 100 if f[0] == "Total" or not s.many else s.s["part"]
            s.many |= f[0] == "Total"
            if re.search(r"/s|[KMG]iB", t): s.s["doing"] = "Downloading" + ("" if f[0] == "Total" or f[0][0] in "#[=0123456789" else " " + f[0])
        elif t.startswith((":: ", "==> ", "\033")) or t.endswith("..."): s.s["doing"] = re.sub(r"^(::|==>)\s*", "", t).rstrip(".")[:120]; s.s["part"] = -1; s.many = False
        if (bar or step) and soft: return
        if bar and not step: return
        t = re.sub(r"\s*\[[#\-\sCco.=>]{4,}\]\s*\d+%", "", t).rstrip()
        if not s.lines or s.lines[-1] != t: s.lines.append(t); del s.lines[:-2000]
    many = late = busy = False; echo = None
    def feed(s, t):
        s.part += t
        while m := re.search(r"\r\n|\n|\r(?!$)", s.part): x, s.part = s.part[:m.start()], s.part[m.end():]; s.line(x, m[0] == "\r")
        if s.part.endswith("\r") and BAR.search(ESC.sub("", s.part)): s.line(s.part[:-1], True)
        s.put(False)
    def quiet(s, t):
        """Nothing new for a moment. Does it wait for an answer?"""
        q = ESC.sub("", s.part.split("\r")[-1]).strip()
        try: flags = termios.tcgetattr(s.master)[3]
        except termios.error: return
        if flags & termios.ICANON and not flags & termios.ECHO and t > 0.6 and q: return s.put(state="asking", ask={"kind": "secret", "text": q}) if not s.s["ask"] else None
        if not q or s.s["ask"] or BAR.search(q): return
        if re.search(r"(?i)press enter", q): return s.answer("", q)
        if SURE.search(q) and not s.d.get("ask"): return s.answer("y", q)
        if m := YES.search(q): s.put(state="asking", ask={"kind": "yes", "text": re.sub(r"^(::|==>)\s*", "", YES.sub("", q)).strip(": "), "yes": m[1][0].isupper()})
        elif t > 1.2 and re.search(r"[:?>\])]$|^==>", q): s.put(state="asking", ask={"kind": "text", "text": q, "before": [l for l in s.lines[-12:]]})
    def answer(s, t, q=""):
        q = q or (s.s["ask"] or {}).get("text", ""); s.lines.append((q + " " + t).strip()) if t or not re.search(r"(?i)press enter", q) else None; s.part = ""; s.echo = t.strip()
        s.put(state="running", ask=None); os.write(s.master, (t.replace("\n", " ") + "\n").encode())

    # ---- what it wants to do as root
    def mine(s, pid):
        while pid > 1:
            if pid == s.child.pid: return True
            try: pid = int(Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[1])
            except (OSError, ValueError): return False
        return False
    def unlock(s):
        if s.d.get("plain"): s.lines.append("Something in it asked for administrator rights. It did not get them, because this job needs none"); return False
        if s.root: return True
        if s.refused: return False
        a, b = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET); s.put(doing="Waiting for your password")
        p = subprocess.Popen(["pkexec", "python3", "-I", str(HERE / "asroot/helper.py"), *s.d.get("only", [])], stdin=b, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); b.close()
        try: ok = bool(a.recv(4096))
        except OSError: ok = False
        if ok: s.root, s.keeper = a, p; return True
        p.wait(); s.refused = True; s.lines.append("No password was given" if p.returncode == 126 else "The password dialog did not work"); return False
    def serve(s, l):
        while True:
            try: c, _ = l.accept()
            except OSError: return
            threading.Thread(target=s.one, args=(c,), daemon=True).start()
    def one(s, c):
        with c, s.turn:
            fds = array.array("i"); code = 1
            try:
                d, anc, _, _ = c.recvmsg(200_000, socket.CMSG_SPACE(12))
                for q, t, x in anc:
                    if q == socket.SOL_SOCKET and t == socket.SCM_RIGHTS: fds.frombytes(x[:len(x) - len(x) % 4])
                pid = struct.unpack("3i", c.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[0]; m = json.loads(d)
                if len(fds) == 3 and s.mine(pid) and not s.stopped and s.unlock():
                    if m["run"] not in ([], ["true"]): s.lines.append("# " + " ".join(m["run"])[:300]); s.put()
                    s.busy = True; s.root.sendmsg([d], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, fds)]); code = json.loads(s.root.recv(4096) or b'{"code":1}')["code"]
            except (OSError, ValueError, KeyError, TypeError): pass
            finally:
                for f in fds: os.close(f)
                s.busy = False; s.put(sure=False)
                try: c.send(json.dumps({"code": code}).encode())
                except OSError: pass

    # ---- orders from the window
    def orders(s, l):
        while True:
            try: c, _ = l.accept()
            except OSError: return
            with c:
                try: m = json.loads(c.recv(20_000))
                except (OSError, ValueError): continue
                if not isinstance(m, dict): continue
                if "answer" in m and s.s["ask"] and s.s["ask"]["kind"] != "secret": s.answer(str(m["answer"])[:2000])
                elif m.get("stop") and (s.s["ask"] or not s.s["sure"]) and not s.stopped: s.stopped = True; threading.Thread(target=s.halt, daemon=True).start()
    def halt(s):
        if not s.child: return
        s.put(doing="Stopping", ask=None)
        for sig in (signal.SIGINT, signal.SIGINT, signal.SIGTERM):
            if s.root:
                try: s.root.send(b'{"stop": true}')
                except OSError: pass
            try: os.killpg(os.tcgetpgrp(s.master), sig)
            except OSError: pass
            for _ in range(80):
                time.sleep(0.05)
                if s.child.poll() is not None: return
    def run(s):
        DIR.mkdir(mode=0o700, exist_ok=True)
        for f in DIR.glob("*.json"):          # an older one of the same kind that ended
            try:
                if (o := json.loads(f.read_text()))["title"] == s.s["title"]:
                    if o["end"]: f.unlink()
                    elif alive(o["id"]): return              # pressed twice
            except (OSError, ValueError, KeyError): pass
        def door(n, kind): x = socket.socket(socket.AF_UNIX, kind); x.bind(str(DIR / f"{s.id}.{n}")); x.listen(4); return x
        a, r = door("sock", socket.SOCK_SEQPACKET), door("root", socket.SOCK_SEQPACKET); s.put(); threading.Thread(target=s.orders, args=(a,), daemon=True).start()
        turn = open(DIR / "turn", "w"); awake = None
        while not s.stopped:
            try: fcntl.flock(turn, fcntl.LOCK_EX | fcntl.LOCK_NB); break
            except OSError: time.sleep(0.2)
        try:
            if s.stopped: return s.put(state="stopped", doing="Stopped", end=time.time())
            try: awake = subprocess.Popen(["systemd-inhibit", "--what=sleep:shutdown:handle-lid-switch", "--who=Ararya Shell", "--why=" + s.s["title"], "--mode=block", "cat"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except OSError: pass
            s.master, tty = pty.openpty(); fcntl.ioctl(tty, termios.TIOCSWINSZ, struct.pack("4H", 40, 110, 0, 0))
            env = dict(os.environ, PATH=f"{HERE / 'asroot'}:{os.environ.get('PATH', '/usr/bin')}" + (f":{Path.home()}/.guix-profile/bin" if os.path.exists('/run/current-system/profile') else ''), ARARYA_ROOT_SOCKET=str(DIR / f"{s.id}.root"), ARARYA_JOB="1", LC_ALL="C.UTF-8", NO_COLOR="1", TERM="xterm", PAGER="cat", GIT_PAGER="cat", SYSTEMD_PAGER="cat")
            s.put(state="running", doing="Starting")
            try: s.child = subprocess.Popen([str(x) for x in s.d["cmd"]], stdin=tty, stdout=tty, stderr=tty, env=env, cwd=s.d.get("dir") or Path.home(), start_new_session=True, preexec_fn=lambda: fcntl.ioctl(0, termios.TIOCSCTTY, 0))
            except OSError as e: s.lines.append(f"{s.d['cmd'][0]}: {e.strerror}"); return s.put(state="failed", doing="It could not be started", end=time.time(), code=127)
            os.close(tty); threading.Thread(target=s.serve, args=(r,), daemon=True).start(); last = time.time(); gone = 0
            while True:
                if select.select([s.master], [], [], 0.15)[0]:
                    try: t = os.read(s.master, 65536)
                    except OSError: break
                    if not t: break
                    s.raw = getattr(s, "raw", b"") + t
                    try: t, s.raw = s.raw.decode(), b""
                    except UnicodeDecodeError as e: t, s.raw = (s.raw[:e.start].decode(), s.raw[e.start:]) if len(s.raw) - e.start < 4 else (s.raw.decode(errors="replace"), b"")
                    last = time.time(); s.feed(t)
                    if s.s["ask"] and s.part == "": s.put(state="running", ask=None)
                else:
                    if s.late: s.put()
                    if s.child.poll() is not None and not s.s["sure"]:
                        gone = gone or time.time()
                        if time.time() - gone > 1: break           # something it left behind still holds the line
                    elif time.time() - last > 0.3: s.quiet(time.time() - last)
            code = s.child.wait(); s.line(s.part, False) if s.part.strip() else None
            said = [l for l in s.lines if not l.startswith("# ")][-1:] or [""]
            how = "stopped" if s.stopped or s.refused and code else "done" if code == 0 else "failed"
            told = why(s.lines) if how == "failed" else None
            s.put(state=how, code=code, fix=told[1] if told else "", ask=None, sure=False, end=time.time(), part=-1, doing="No password, so nothing more was done" if how == "stopped" and s.refused else "Stopped" if how == "stopped" else told[0] if told else re.sub(r"^(::|==>|\s)*", "", said[0])[:160] or ("Done" if code == 0 else "It did not work"))
        finally:
            if s.root: s.root.close()
            if awake: awake.stdin.close()
            a.close(); r.close()
            for x in ("sock", "root"): (DIR / f"{s.id}.{x}").unlink(missing_ok=True)


def tell(i, m):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET); s.connect(str(DIR / f"{i}.sock")); s.send(json.dumps(m).encode()); s.close()
def alive(i):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    try: s.connect(str(DIR / f"{i}.sock")); return True
    except OSError: return False
    finally: s.close()
def watch():
    was, seen = None, {}
    while os.getppid() != 1:
        now = {}
        for f in DIR.glob("*.json") if DIR.is_dir() else []:
            try: now[f.name] = f.stat().st_mtime_ns
            except OSError: pass
        if now != was:
            for n, t in now.items():
                if seen.get(n, (0,))[0] != t:
                    try: d = json.loads((DIR / n).read_text())
                    except (OSError, ValueError): continue
                    if not d["end"] and not alive(d["id"]): d |= {"state": "failed", "doing": "It ended unexpectedly", "end": time.time()}
                    seen[n] = (t, d)
            was = now; print(json.dumps([seen[n][1] for n in sorted(now) if n in seen]), flush=True)
        time.sleep(0.2 if any(not seen[n][1]["end"] for n in now if n in seen) else 0.5)


if __name__ == "__main__":
    w, *a = sys.argv[1:] or [""]
    if a and w != "start" and not re.fullmatch(r"[0-9a-f]+", a[0]): sys.exit("Which job?")
    if w == "start" and a:
        signal.signal(signal.SIGHUP, signal.SIG_IGN); signal.signal(signal.SIGINT, signal.SIG_IGN); Job(json.loads(a[0])).run()
    elif w == "watch":
        try: watch()
        except (BrokenPipeError, KeyboardInterrupt): pass
    elif w in ("answer", "stop") and a:
        try: tell(a[0], {"answer": " ".join(a[1:])} if w == "answer" else {"stop": True})
        except OSError: sys.exit("That job is over")
    elif w == "clear" and a:
        if not alive(a[0]): (DIR / f"{a[0]}.json").unlink(missing_ok=True)
    else: sys.exit(__doc__)
