#!/usr/bin/env python3
"""Fixed color themes for Ararya Shell.
  palette.py apply ID                fill every matugen template with a theme from config/palettes.json
  palette.py taste ID PICTURE SCHEME fill only the one of the shell; ID can be "wallpaper"
  palette.py styles PICTURE          what every color style would make of a picture (JSON)
  palette.py one ID TEMPLATE FILE    fill only this one
The same templates as for wallpaper colors, so apps follow either way."""
import json, os, re, subprocess, sys, tomllib
from pathlib import Path

HOME = Path.home()
MATUGEN = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "matugen/config.toml"
# colors the templates keep constant with wallpaper colors, and what a theme uses instead
FIXED = {"#e5787a": "red", "#f09a9b": "red", "#93c79a": "green", "#aed8b3": "green", "#8fd694": "green", "#e0bd84": "yellow", "#ecd2a6": "yellow", "#ffb454": "orange", "#e3a37d": "orange", "#86c5bd": "teal", "#e79bb8": "pink"}


def mix(a, b, t):
    a, b = (tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


def light(c):
    r, g, b = (int(c[i:i + 2], 16) / 255 for i in (1, 3, 5))
    lin = lambda v: v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)


def on(c, p):
    """The readable text color on top of c."""
    ratio = lambda a, b: (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05)
    dark, pale = (p["text"], p["bg"]) if p["light"] else (p["bg"], p["text"])
    best = max((dark, pale), key=lambda t: ratio(c, t))
    return best if ratio(c, best) >= 4.5 else max(("#000000", "#ffffff"), key=lambda t: ratio(c, t))


def roles(p):
    r = {"surface_container_lowest": p["bg"], "surface_container_low": p["low"], "surface": p["base"], "background": p["base"], "surface_dim": p["bg"], "surface_container": p["mid"],
        "surface_container_high": p["high"], "surface_container_highest": p["top"], "surface_bright": p["top"], "surface_variant": p["high"], "outline_variant": p["line"], "outline": p["dim"],
        "on_surface": p["text"], "on_background": p["text"], "on_surface_variant": p["sub"], "inverse_surface": p["text"], "inverse_on_surface": p["bg"], "inverse_primary": p["accent"], "shadow": "#000000", "scrim": "#000000", "surface_tint": p["accent"], "source_color": p["accent"]}
    for name, c in (("primary", p["accent"]), ("secondary", p["accent3"]), ("tertiary", p["accent2"]), ("error", p["red"])):
        # a quiet tint of the accent, used for what is selected
        box = mix(p["mid"], p["accent"] if name == "secondary" else c, 0.24)
        r |= {name: c, "on_" + name: on(c, p), name + "_container": box, f"on_{name}_container": on(box, p), name + "_fixed": c, name + "_fixed_dim": c}
    return r


def fill(text, p):
    r = roles(p)
    def one(m):
        if m[1] not in r: sys.exit(f"No color for {m[1]}")
        return r[m[1]] if m[2] == "hex" else r[m[1]][1:]
    text = re.sub(r"\{\{\s*colors\.(\w+)\.\w+\.(hex_stripped|hex)\s*\}\}", one, text)
    text = re.sub("|".join(FIXED), lambda m: p[FIXED[m[0]]], text)
    return text.replace('M.type = "dark"', 'M.type = "light"') if p["light"] else text


def named(ident):
    p = next((x for x in json.loads((Path(__file__).parent.parent / "config/palettes.json").read_text()) if x["id"] == ident), None)
    return p or sys.exit(f"No theme called {ident}")


def apply(ident):
    p = named(ident)
    templates = tomllib.loads(MATUGEN.read_text())["templates"]
    done = [(Path(t["output_path"]).expanduser(), fill(Path(t["input_path"]).expanduser().read_text(), p)) for t in templates.values() if Path(t["input_path"]).expanduser().exists()]
    for path, text in done:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    for t in templates.values():
        if t.get("post_hook"): subprocess.run(["sh", "-c", t["post_hook"]], capture_output=True, timeout=20, env=os.environ | {"ARARYA_MODE": "light" if p["light"] else "dark"})


def taste(ident, picture, scheme):
    t = tomllib.loads(MATUGEN.read_text())["templates"]["quickshell"]; source, to = (Path(t[k]).expanduser() for k in ("input_path", "output_path"))
    if ident != "wallpaper": to.write_text(fill(source.read_text(), named(ident))); return
    RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-taste.toml"
    RUN.write_text(f"[config]\n[templates.quickshell]\ninput_path = {json.dumps(str(source))}\noutput_path = {json.dumps(str(to))}\n")
    subprocess.run(["matugen", "image", picture, "-c", str(RUN), "--mode", "dark", "--source-color-index", "0", "--type", scheme], capture_output=True, timeout=20)


STYLES = ("tonal-spot", "vibrant", "expressive", "fidelity", "content", "fruit-salad", "rainbow", "neutral", "monochrome", "smart")
def styles(picture):
    """Nothing is written. A style this matugen does not know is left out."""
    asked = {n: subprocess.Popen(["matugen", "image", picture, "--mode", "dark", "--source-color-index", "0", "--type", "scheme-" + n, "--dry-run", "--json", "hex"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) for n in STYLES}
    got = {}
    for n, p in asked.items():
        try: c = json.loads(p.communicate(timeout=20)[0])["colors"]; got["scheme-" + n] = [c[k]["default"]["color"] for k in ("surface_container_lowest", "surface_container_high", "primary", "secondary", "tertiary", "secondary_container")]
        except (ValueError, KeyError, subprocess.TimeoutExpired): p.kill()
    print(json.dumps(got))


if len(sys.argv) == 3 and sys.argv[1] == "styles": styles(sys.argv[2])
elif len(sys.argv) == 5 and sys.argv[1] == "taste": taste(*sys.argv[2:])
elif len(sys.argv) == 3 and sys.argv[1] == "apply": apply(sys.argv[2])
elif len(sys.argv) == 5 and sys.argv[1] == "one": Path(sys.argv[4]).write_text(fill(Path(sys.argv[3]).read_text(), named(sys.argv[2])))
else: sys.exit(__doc__)
