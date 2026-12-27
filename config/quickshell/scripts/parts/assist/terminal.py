"""What runs in a terminal: signing in, and commands you agreed to."""
import os, re, shutil, signal, subprocess, time
import harness
from . import people
from .base import RUN, text

def sweep():
    """What commands printed is not kept longer than a day."""
    for f in RUN.glob("*") if RUN.is_dir() else []:
        try:
            if time.time() - f.stat().st_mtime > 86400 and f.is_file(): f.unlink()
        except OSError: pass

def login(e, i, way=""):
    """In the terminal: the agent's own sign-in, for one account."""
    a = harness.AGENTS[e]; end = RUN / f"login-{e}-{i or 'main'}.end"
    print(f"\033[1m{a.name}\033[0m: sign in here. Ararya Shell does not see what you type." + (" Close it with /quit when you are signed in." if not a.login else "") + "\n", flush=True)
    code = subprocess.run(a.signing(i, way), env=a.env(i), cwd=people.room()).returncode; RUN.mkdir(mode=0o700, exist_ok=True); end.write_text(str(code))
    print(f"\n\033[2m{'Done' if code == 0 else 'It did not finish'}. Press Enter to close\033[0m", flush=True)
    try: input()
    except EOFError: pass

def run(ident, command):
    """In the terminal: shows the command, runs it, keeps the output for the button "Send the result"."""
    RUN.mkdir(mode=0o700, exist_ok=True); log, end = RUN / (ident + ".log"), RUN / (ident + ".end")
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    print(f"\033[1m{command}\033[0m\n", flush=True)
    a = ["script", "-qefc", command, str(log)] if shutil.which("script") else ["bash", "-c", command]
    code = subprocess.run(a, env=dict(os.environ, SHELL="/bin/bash"), preexec_fn=lambda: signal.signal(signal.SIGINT, signal.SIG_DFL)).returncode
    s = re.sub(r"\AScript started.*\n|\nScript done.*\n?\Z", "", text(log)); log.write_text(s); end.write_text(str(code))
    print(f"\n\033[2m{'Done' if code == 0 else f'Ended with code {code}'}. Press Enter to close\033[0m", flush=True)
    try: input()
    except EOFError: pass
