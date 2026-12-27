"""The key for Gemini, in the keyring."""
import os, subprocess
from . import people
from .base import STATE, text

def SECRET(): return ["ararya-shell", "gemini", "purpose", "api-key" + ("-" + people.who("gemini") if people.who("gemini") else "")]
def KEYFILE(): return STATE / ("gemini" + ("-" + people.who("gemini") if people.who("gemini") else "") + ".key")

def load_key():
    try: k = subprocess.run(["secret-tool", "lookup", *SECRET()], capture_output=True, text=True, timeout=25, stdin=subprocess.DEVNULL).stdout.strip()
    except (OSError, subprocess.TimeoutExpired): k = ""
    return k or text(KEYFILE()).strip()

def save_key(k):
    """In the keyring, or without one in a file only you can read."""
    try:
        if k: ok = subprocess.run(["secret-tool", "store", "--label=Ararya Shell: Gemini" + (" (" + people.name_of("gemini", people.who("gemini")) + ")" if people.who("gemini") else ""), *SECRET()], input=k, capture_output=True, text=True, timeout=40).returncode == 0
        else: subprocess.run(["secret-tool", "clear", *SECRET()], capture_output=True, timeout=40); ok = True
    except (OSError, subprocess.TimeoutExpired): ok = not k
    KEYFILE().unlink(missing_ok=True)
    if k and not ok:
        STATE.mkdir(parents=True, exist_ok=True)
        with open(os.open(KEYFILE(), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f: f.write(k)
