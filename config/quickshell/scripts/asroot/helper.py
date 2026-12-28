"""Runs the commands of one job as root. Started by job.py through pkexec, so you gave your password for this job, and it ends with it.
  helper.py [PROGRAM...]     only these programs, when there are any
Its orders come over the socket on stdin, which nobody else can open."""
import array, json, os, shutil, signal, socket, subprocess, sys, threading

only = sys.argv[1:]; PATH = "/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/sbin:/bin:/run/current-system/sw/bin:/run/current-system/profile/bin:/run/current-system/profile/sbin:/usr/local/lib/ararya/services"; now = None
s = socket.socket(fileno=os.dup(0)); lock = threading.Lock()
def tell(**m):
    with lock:
        try: s.send(json.dumps(m).encode())
        except OSError: pass
def end(p): p.wait(); tell(code=p.returncode if p.returncode >= 0 else 128 - p.returncode)
def run(m, fds):
    global now
    a = m["run"]
    if not a: return tell(code=0)
    at = shutil.which(a[0], path=PATH) if "/" not in a[0] else a[0]
    if not at or only and at not in [f"{d}/{os.path.basename(a[0])}" for d in ("/usr/bin", "/usr/sbin", "/sbin", "/bin", "/run/current-system/sw/bin", "/run/current-system/profile/bin", "/run/current-system/profile/sbin", "/usr/local/lib/ararya/services")] + ["/usr/local/bin/pacman", "/usr/local/sbin/pacman"] or only and os.path.basename(a[0]) not in only: os.write(fds[2], f"{a[0]}: not allowed in this job\n".encode()); return tell(code=1)
    env = {"PATH": PATH, "HOME": "/root", "USER": "root", "LOGNAME": "root", "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "TERM": "xterm", "NO_COLOR": "1", "SYSTEMD_PAGER": "cat", "SUDO_UID": os.environ.get("PKEXEC_UID", "")}
    try: now = subprocess.Popen([at, *a[1:]], stdin=fds[0], stdout=fds[1], stderr=fds[2], env=env, cwd=m["cwd"] if os.path.isdir(m.get("cwd", "")) else "/", start_new_session=True)
    except OSError as e: os.write(fds[2], f"{a[0]}: {e.strerror}\n".encode()); return tell(code=127)
    threading.Thread(target=end, args=(now,)).start()
signal.signal(signal.SIGINT, signal.SIG_IGN); signal.signal(signal.SIGHUP, signal.SIG_IGN); tell(ready=True)
while True:
    try: d, anc, _, _ = s.recvmsg(200_000, socket.CMSG_SPACE(12))
    except OSError: break
    if not d: break                      # the job is over; a command that still runs is waited for
    fds = array.array("i")
    for l, t, x in anc:
        if l == socket.SOL_SOCKET and t == socket.SCM_RIGHTS: fds.frombytes(x[:len(x) - len(x) % 4])
    try:
        m = json.loads(d)
        if m.get("stop"):
            if now and now.poll() is None: os.killpg(now.pid, signal.SIGINT)
        elif "run" in m and len(fds) == 3: run(m, fds)
    except (ValueError, KeyError, OSError): tell(code=1)
    finally:
        for f in fds: os.close(f)
