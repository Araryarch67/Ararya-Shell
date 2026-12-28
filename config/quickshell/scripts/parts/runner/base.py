"""What every part of Ararya Runner uses: folders, kinds of files, and a few small helpers."""
import contextlib, os, shutil, subprocess, sys
from pathlib import Path

HOME = Path.home()
SELF = Path(__file__).resolve().parents[2] / "runner.py"      # started again to look after a program
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
ROOT = DATA / "ararya/runner"
BOOK, PICS, MENU = ROOT / "programs.json", ROOT / "icons", DATA / "applications"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-runner"
TYPES = ["application/x-ararya-program", "application/vnd.microsoft.portable-executable", "application/x-ms-dos-executable", "application/x-msdownload", "application/x-msi", "application/vnd.android.package-archive", "application/x-apple-diskimage"]
KINDS = {".exe": "windows", ".msi": "windows", ".apk": "android", ".dmg": "mac", ".pkg": "mac"}
# a file Windows programs often lack, and what winetricks calls the package it is in
PARTS = [(r"(vcruntime|msvcp|mfc|vcomp|concrt)14\d", "vcrun2022", "Visual C++ 2015-2022"), (r"(msvcr|msvcp|mfc|vcomp)120", "vcrun2013", "Visual C++ 2013"), (r"(msvcr|msvcp|mfc|vcomp)110", "vcrun2012", "Visual C++ 2012"), (r"(msvcr|msvcp|mfc|vcomp)100", "vcrun2010", "Visual C++ 2010"),
    (r"(msvcr|msvcp|mfc)90", "vcrun2008", "Visual C++ 2008"), (r"mfc42", "mfc42", "Visual C++ 6"), (r"msvbvm60", "vb6run", "Visual Basic 6"), (r"d3dx9_\d+", "d3dx9", "DirectX 9"), (r"d3dx10_\d+", "d3dx10", "DirectX 10"), (r"d3dx11_\d+", "d3dx11_43", "DirectX 11"), (r"d3dcompiler_47", "d3dcompiler_47", "the DirectX compiler"), (r"xinput1_\d", "xinput", "controllers")]
SERVANTS = {"wineserver", "services.exe", "winedevice.exe", "explorer.exe", "plugplay.exe", "svchost.exe", "rpcss.exe", "tabtip.exe", "conhost.exe"}

ARCH = os.path.exists("/etc/pacman.conf")          # elsewhere, what the distribution does not have is not asked for

class Bad(Exception): pass

def path(t):
    import urllib.parse
    p = Path(urllib.parse.unquote(t[7:]) if t.startswith("file://") else t).expanduser(); p = Path(os.path.abspath(p))
    if p.suffix.lower() not in KINDS: raise Bad("This opens Windows programs (.exe, .msi), Android apps (.apk) and macOS apps (.dmg, .pkg). Is it in a .zip or .rar? Unpack that first")
    if not p.is_file(): raise Bad("The file is not there any more")
    return p

def missing(packs):
    try: return subprocess.run(["pacman", "-T", *([] if ARCH else ["--offered"]), *packs], capture_output=True, text=True, timeout=90).stdout.split() if packs else []
    except (OSError, subprocess.SubprocessError): return []

def lacking(layer): return [] if layer == "android" else (["darling-bin"] if not shutil.which("darling") else []) if layer == "mac" else (["umu-launcher"] if not shutil.which("umu-run") else []) if layer == "proton" else ([] if shutil.which("wine") else ["wine"]) + missing(["wine-mono", "wine-gecko"])

def tell(title, words, icon=""):
    with contextlib.suppress(OSError, subprocess.TimeoutExpired): subprocess.run(["notify-send", "-a", "Ararya Runner", *(["-i", icon] if icon else []), title, words.replace("<", " ").replace("&", " ")], timeout=5, capture_output=True)

def alone(*a):
    subprocess.Popen([sys.executable, "-I", str(SELF), *a], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, cwd=HOME)
