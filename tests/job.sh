#!/usr/bin/env bash
# Installing without a terminal: progress, questions, stop, and what runs as root. pkexec and pacman are stand-ins, nothing is installed.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$T"/{bin,run}; export T XDG_RUNTIME_DIR=$T/run PATH=$T/bin:$PATH
f() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
f pkexec 'echo asked >> "$T/asked"; [ ! -e "$T/no" ] || exit 126; exec "$@"'; f systemd-inhibit 'exec cat'
python3 -I - "$S" "$T" <<'P'
import json, subprocess, sys, time
from pathlib import Path
S, T = sys.argv[1], Path(sys.argv[2]); J = T / "run/ararya-jobs"; bad = 0
def ok(what, good, more=""):
    global bad
    print(("ok   " if good else "FAIL ") + what, "" if good else more); bad |= not good
def start(sh, title="A job", **k): return subprocess.Popen([sys.executable, "-I", S + "/job.py", "start", json.dumps({"title": title, "cmd": ["bash", "-c", sh]} | k)])
def look(title="A job"):
    for f in J.glob("*.json"):
        try: d = json.loads(f.read_text())
        except FileNotFoundError: continue          # a new job puts the old one of its name away
        if d["title"] == title: return d
    return {}
def until(f, title="A job", t=15):
    end = time.time() + t
    while time.time() < end:
        d = look(title)
        if d and f(d): return d
        time.sleep(0.03)
    return look(title)
def tell(d, *a): return subprocess.run([sys.executable, "-I", S + "/job.py", a[0], d["id"], *a[1:]], capture_output=True, text=True)
def asked(): n = (T / "asked").read_text().count("asked") if (T / "asked").exists() else 0; (T / "asked").unlink(missing_ok=True); return n
(T / "bin/fake").write_text(r'''#!/bin/bash
echo ":: Starting full system upgrade..."; printf ':: Proceed with installation? [Y/n] '; read a; echo "got $a"
printf ' linux  10 MiB 5 MiB/s 00:01 [####----] 50%%\r'; sleep .4; printf ' linux  10 MiB 5 MiB/s 00:00 [########] 100%%\n'
printf '(1/2) upgrading linux      [###---] 50%%\r'; sleep .5; printf '(1/2) upgrading linux      [######] 100%%\n'; sleep .3; printf '\e[1mReplace a with b?\e[0m [Y/n] '; read b; echo "then $b"
'''); (T / "bin/fake").chmod(0o755); p = start('sudo "$T/bin/fake"')
d = until(lambda d: d["doing"] == "Upgrading linux" and d["part"] == 0.25); ok("shows what it does and how far it is", d.get("part") == 0.25, d)
tell(d, "stop"); time.sleep(0.1); ok("cannot be stopped in the middle of an upgrade", look()["state"] == "running", look())
d = until(lambda d: d["ask"]); ok("a real question becomes a button", d["ask"] == {"kind": "yes", "text": "Replace a with b?", "yes": True}, d)
tell(d, "answer", "n"); p.wait(10); d = look(); ok("the answer arrives; what you already chose is not asked again", d["state"] == "done" and "got y" in d["log"] and "y" not in d["log"] and "then n" in d["log"] and not any("[#" in l for l in d["log"]), d)
asked(); start('sudo -v && sudo id -u && echo piped | sudo tee "$T/x" >/dev/null && sudo true && (exit 3)').wait(10); d = look(); ok("one password for all of it, and the exit code counts", asked() == 1 and (T / "x").read_text() == "piped\n" and d["state"] == "failed" and d["code"] == 3 and "# id -u" in d["log"], d)
start('sudo tee "$T/y" </dev/null; sudo /usr/bin/../bin/tee "$T/y" </dev/null; sudo true; sudo sh -c "touch $T/y"', only=["true"]).wait(10); ok("only the programs the job is for", not (T / "y").exists() and "tee: not allowed in this job" in look()["log"], look())
(T / "no").touch(); asked(); start("sudo true || sudo true || exit 1").wait(10); d = look(); ok("no password: asked once, nothing done", asked() == 1 and d["state"] == "stopped" and "No password" in d["doing"], d); (T / "no").unlink()
p = start('echo "$ARARYA_ROOT_SOCKET" > "$T/at"; sleep 1.5'); until(lambda d: (T / "at").exists() and (T / "at").read_text()); asked()
r = subprocess.run([S + "/asroot/sudo", "touch", str(T / "z")], env={"ARARYA_ROOT_SOCKET": (T / "at").read_text().strip(), "PATH": "/usr/bin"}); ok("another program cannot use it", r.returncode and asked() == 0 and not (T / "z").exists()); p.wait(10)
a, b = start('date +%s%N > "$T/1"; sleep .8; date +%s%N > "$T/1e"', "One"), None; until(lambda d: d["state"] == "running", "One"); b = start('date +%s%N > "$T/2"', "Two"); c = start("echo twice > $T/twice", "One"); c.wait(5); a.wait(10); b.wait(10)
ok("one after the other, and pressing twice starts it once", int((T / "2").read_text()) > int((T / "1e").read_text()) and not (T / "twice").exists())
p = start("sleep 60"); d = until(lambda d: d["state"] == "running" and d["doing"] == "Starting"); time.sleep(0.4); tell(d, "stop"); p.wait(12); ok("stops", look()["state"] == "stopped", look())
p = start("sudo sleep 61.7"); d = until(lambda d: "# sleep 61.7" in d.get("log", [])); time.sleep(0.3); tell(d, "stop"); p.wait(14); ok("stops what runs as root too", look()["state"] == "stopped" and subprocess.run(["pgrep", "-xf", "sleep 61.7"], capture_output=True).returncode == 1, look())
p = start("printf 'Password: '; read -s x; echo \"$x\""); d = until(lambda d: d["ask"]); ok("a password is never typed into a job", d["ask"]["kind"] == "secret" and tell(d, "answer", "hunter2") and look()["ask"], d); tell(d, "stop"); p.wait(14)
start("read -p 'Press Enter to close '; echo end").wait(10); ok("does not wait for an Enter nobody can press", look()["state"] == "done", look())
asked(); start("sudo true; exit 1", plain=True).wait(10); d = look(); ok("the code of a project cannot ask for your password", asked() == 0 and d["state"] == "failed" and any("administrator" in l for l in d["log"]), d)
start("echo 'error: failed to synchronize'; echo 'error: failed to init transaction (unable to lock database)'; exit 1").wait(10); d = look(); ok("says in plain words what went wrong, and what helps", d["fix"] == "unlock" and "Another program" in d["doing"] and d["job"]["title"] == "A job", d)
tell(look(), "clear"); ok("a finished job can be put away", not look())
sys.exit(bad)
P
