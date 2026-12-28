"""Where programs and their files are. Every distribution has its own idea of that."""
import os, re
from pathlib import Path

DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
ALSO = {"httpd": ("apache2",)}

class Bin:
    """BIN / "caddy" is the caddy of this computer. What Ararya Dev brought through Nix comes after what the distribution has."""
    def dirs(s):
        if only := os.environ.get("ARARYA_DEV_BIN"): return [Path(only)]
        mine = str(DATA / "ararya/dev"); newest = sorted(Path("/usr/lib/postgresql").glob("*/bin"), key=lambda p: int(p.parent.name) if p.parent.name.isdigit() else 0)[::-1]
        l = ["/usr/bin", "/usr/sbin", "/usr/libexec", *newest, *(x for x in os.environ.get("PATH", "").split(":") if x.startswith("/") and not x.startswith(mine)), DATA / "ararya/more/bin", Path.home() / ".nix-profile/bin", "/run/current-system/sw/bin"]
        return [p for p in dict.fromkeys(map(Path, l)) if p.is_dir()]
    def __truediv__(s, name): return next((d / n for n in (name, *ALSO.get(name, ())) for d in s.dirs() if (d / n).exists()), s.dirs()[0] / name)
    def phps(s):
        """(php, its php-fpm or None), one pair for each place and version"""
        for d in s.dirs():
            for f in sorted(d.iterdir()):
                m = re.fullmatch(r"php(-legacy|\d\.?\d)?", f.name)
                if not m: continue
                v = m[1] or ""; names = ["php-fpm" + v, f"php{v}-fpm", *([] if v else sorted((x.name for x in d.with_name("sbin").glob("php-fpm[0-9]*")), reverse=True))]
                yield f, next((x / n for n in names for x in (d, d.with_name("sbin")) if (x / n).exists()), None)

def near(name, *others):
    """a file that belongs to a program: at the first of these places, or next to the program itself, as in Nix"""
    p = (Bin() / name[0]).resolve().parent.parent / name[1]
    return next((Path(x) for x in others if Path(x).exists()), p)
