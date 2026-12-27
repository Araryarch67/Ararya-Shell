#!/usr/bin/env python3
"""The icon theme "Ararya": plain flat folders and the same line icons as the shell. Apps keep the icons of Tela.

icons.py    writes ~/.local/share/icons/Ararya in the colors of the theme in use

KDE apps color the icons themselves (the ColorScheme classes), everything else gets the colors written in the files.
"""
import json, os, re, shutil, sys
from pathlib import Path

HOME = Path.home()
SHELL = Path(__file__).resolve().parent.parent
OUT = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "icons/Ararya"
INDEX = """[Icon Theme]
Name=Ararya
Comment=Flat folders and line icons of Ararya Shell
Inherits={inherits}
Example=folder
FollowsColorScheme=true
KDE-Extensions=.svg
Directories=actions,places-menu,places-small,places,devices,mimetypes
ScaledDirectories={scaled}

[actions]
Context=Actions
Size=22
MinSize=8
MaxSize=512
Type=Scalable

[places-menu]
Context=Places
Size=20
MinSize=8
MaxSize=20
Type=Scalable

[places-small]
Context=Places
Size=22
MinSize=21
MaxSize=24
Type=Scalable

[places]
Context=Places
Size=64
MinSize=25
MaxSize=512
Type=Scalable

[devices]
Context=Devices
Size=22
MinSize=8
MaxSize=512
Type=Scalable

[mimetypes]
Context=MimeTypes
Size=64
MinSize=8
MaxSize=512
Type=Scalable
"""
# On a scaled screen the sidebar asks for 22 at twice the size. Without folders for that it gets the ones for 44: large colored folders, not lines
PARTS, SCALES = re.search("^Directories=(.*)$", INDEX, re.M)[1].split(","), (2, 3)
# the first match decides, on the name of the type and then on what it is generally
KINDS = [
    (r"pdf|postscript|djvu", "picture_as_pdf"), (r"^font|x-font", "text_fields"), (r"iso9660|efi.iso|cd-image|raw-disk|-disk-image|qemu-disk|virtualbox-(vdi|vmdk|vhd)", "album"),
    (r"spreadsheet|ms-excel|csv|tab-separated", "table_chart"), (r"presentation|powerpoint|slideshow", "slideshow"), (r"epub|mobipocket|comicbook|x-cb[7rzt]|ebook", "menu_book"),
    (r"word|opendocument.text|rtf|wordperfect|abiword|office-document", "article"), (r"^image|x-office-drawing|krita|x-xcf", "image"), (r"^video|matroska|x-shockwave|dash.xml", "movie"),
    (r"^audio|x-smaf|playlist|mpegurl", "music_note"), (r"alpm-package|x-rpm|vnd.debian|x-deb|flatpak|snap$|appimage|android.package", "deployed_code"),
    (r"zip|x-tar|compress|7z|rar|archive|zstd|x-xz|bzip|lz(ma|ip|4|o)|cpio|x-lha|arj|package-x", "folder_zip"),
    (r"sqlite|x-sql|sql$|msaccess|database", "database"), (r"certificate|pgp|pkcs|x-pem|keys$|x-x509|kdbx", "key"), (r"calendar", "calendar_month"), (r"^message|mbox|vcard", "mail"),
    (r"shellscript|x-csh|x-bat|x-msdos-program|x-executable|sharedlib|pie-executable|x-msdownload|portable-executable|x-elf", "terminal"),
    (r"html|x-mswinurl|x-url", "public"), (r"desktop|x-(ini|systemd|kde|gnome|theme)|toml|yaml|config|\bconf\b|properties", "settings"), (r"extension|plugin|x-java", "extension"),
    (r"text-x-script|javascript|typescript|json|xml|x-(python|perl|ruby|php|lua|go|rust|c|csrc|chdr|c\+\+|java|kotlin|swift|dart|haskell|scala|qml|cmake|makefile|patch|scheme|lisp|asm|r|vala|tcl|sass|scss|less)|css|diff|source|jupyter", "code"),
    (r"^text", "description"),
]


# folders for a purpose, which Dolphin offers too: what stands on them and their color
MARKS = {"bookmark": ("bookmark", "orange"), "cloud": ("cloud", "cyan"), "development": ("code", "violet"), "games": ("stadia_controller", "green"), "mail": ("mail", "blue"),
    "print": ("print", "grey"), "tar": ("folder_zip", "brown"), "temp": ("hourglass_empty", "yellow"), "important": ("priority_high", "red")}
# Dolphin lets you give a folder a color. On a dark theme and on a light one
TINTS = {"red": ("#f2777a", "#d33d44"), "orange": ("#f5a262", "#d9731a"), "yellow": ("#f2cd66", "#cf9a06"), "green": ("#86cf8e", "#3a9a48"), "cyan": ("#66cfd0", "#138f94"), "blue": ("#76a9f5", "#2f6fd6"),
    "violet": ("#b59af2", "#7a51cf"), "magenta": ("#ee8fc4", "#c43d87"), "brown": ("#c6a184", "#8d6242"), "grey": ("#a9b1b8", "#747d85"), "black": ("#5b636a", "#3b4147")}


def colors():
    mode = os.environ.get("ARARYA_MODE")
    dark, text, accent = mode != "light", "#dfe3e6", "#8ab4f8"
    try:
        c = json.loads((SHELL / "colors.json").read_text())
        c = c.get("colors", c)
        pick = lambda *n: next((c[k] for k in n if isinstance(c.get(k), str) and re.fullmatch(r"#[0-9a-fA-F]{6}", c[k])), None)
        text, accent = pick("on_surface", "onSurface", "text") or text, pick("primary", "accent") or accent
        if mode not in ("dark", "light"): dark = sum(int(text[i:i + 2], 16) for i in (1, 3, 5)) > 384
    except (OSError, ValueError, AttributeError):
        pass
    return dark, text, accent


def svg(size, text, accent, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}"><defs><style id="current-color-scheme" type="text/css">'
            f'.ColorScheme-Text{{color:{text};}}.ColorScheme-Accent{{color:{accent};}}</style></defs>{body}</svg>\n')


def main():
    names, glyphs = (json.loads((SHELL / "assets/icons" / f).read_text()) for f in ("names.json", "glyphs.json"))
    dark, text, accent = colors()
    new = OUT.with_name(f".Ararya-{os.getpid()}")
    shutil.rmtree(new, ignore_errors=True)

    def shape(path, x, y, size, cls="ColorScheme-Text", more=""):
        k = size / 960
        return f'<path class="{cls}" fill="currentColor"{more} transform="translate({x:g} {y:g}) scale({k:.5g})" d="{path}"/>'

    def put(folder, first, others, content):
        d = new / folder
        d.mkdir(parents=True, exist_ok=True)
        (d / f"{first}.svg").write_text(content)
        for o in others:
            if not (d / f"{o}.svg").exists(): (d / f"{o}.svg").symlink_to(f"{first}.svg")

    line, fill = glyphs["line"], glyphs["fill"]
    for part, folder in (("actions", "actions"), ("plain", "devices")):
        for g, n in names[part].items():
            n = n.split()
            put(folder, n[0], n[1:], svg(22, text, accent, shape(line[g], 1, 1, 20)))
    back = '<path class="ColorScheme-Accent" fill="currentColor" opacity=".55" d="M10 11h14.5a5 5 0 0 1 3.5 1.45L31.6 16H54a5 5 0 0 1 5 5v20H5V16a5 5 0 0 1 5-5z"/>'
    front = '<rect class="ColorScheme-Accent" fill="currentColor" x="5" y="21" width="54" height="33" rx="5.5"/>'
    for g, n in names["places"].items():
        n = n.split()
        for folder in ("places-small", "places-menu"): put(folder, n[0], n[1:] + [f"{x}-symbolic" for x in n], svg(22, text, accent, shape(line[g], 1, 1, 20)))
        mark = "" if g in ("folder", "folder_open") else shape(fill[g], 22, 27.5, 20, more=' opacity=".5"').replace("currentColor", "#000000")
        put("places", n[0], n[1:], svg(64, text, accent, back + front + mark))
    # in menus: what a folder looks like, where the sidebar has lines
    small = lambda body, sign="": svg(22, text, accent, f'<g transform="translate(-.6 -.75) scale(.3625)">{body}{sign}</g>')
    for n in ("inode-directory", "folder-music"): (new / "places-menu" / f"{n}.svg").unlink()
    put("places-menu", "inode-directory", [], small(back + front))
    put("places-menu", "folder-music", [], small(back + front, shape(fill["music_note"], 17.5, 23, 29, more=' opacity=".72"').replace("currentColor", "#000000")))
    for name, (glyph, tint) in {**{n: ("", n) for n in TINTS}, **MARKS}.items():
        color = TINTS[tint][0 if dark else 1]
        whole = (back + front).replace("currentColor", color).replace(' class="ColorScheme-Accent"', "")
        sign = lambda size, y: shape(fill[glyph], 32 - size / 2, y, size, more=' opacity=".72"').replace("currentColor", "#000000") if glyph else ""
        for folder, picture in (("places", svg(64, text, accent, whole + sign(22, 26.5))), ("places-small", small(whole, sign(29, 23))), ("places-menu", small(whole, sign(29, 23)))):
            if (new / folder / f"folder-{name}.svg").exists() or (new / folder / f"folder-{name}.svg").is_symlink(): (new / folder / f"folder-{name}.svg").unlink()
            put(folder, f"folder-{name}", [], picture)
    sheet = '<path class="ColorScheme-Accent" fill="currentColor" opacity="{}" d="M18 6h19.5a5 5 0 0 1 3.55 1.47l9.48 9.48A5 5 0 0 1 52 20.5V52a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6V12a6 6 0 0 1 6-6z"/>'.format(".2" if dark else ".28")
    types = {}
    try:
        types = {t.strip().replace("/", "-"): "" for t in Path("/usr/share/mime/types").read_text().split("\n") if "/" in t and not t.startswith(("inode/", "x-content/"))}
        for l in Path("/usr/share/mime/generic-icons").read_text().split("\n"):
            if ":" in l: types[l.split(":")[0].replace("/", "-")] = l.split(":")[1]
    except OSError:
        pass
    for n in ("text-x-generic", "text-x-script", "text-html", "image-x-generic", "video-x-generic", "audio-x-generic", "font-x-generic", "package-x-generic", "x-office-document", "x-office-spreadsheet",
              "x-office-presentation", "x-office-drawing", "x-office-calendar", "application-x-executable", "application-pdf", "application-octet-stream", "application-x-zerosize", "unknown"): types.setdefault(n, "")
    of = {}
    for t, general in types.items():
        g = next((g for what in (t, general) if what for r, g in KINDS if re.search(r, what)), "note")
        of.setdefault(g, []).append(t)
    for g, n in of.items():
        put("mimetypes", f"ararya-{g}", n, svg(64, text, accent, sheet + shape(fill[g], 20, 24, 24, "ColorScheme-Accent")))
    index = INDEX.format(scaled=",".join(f"{p}@{k}x" for k in SCALES for p in PARTS), inherits=("Tela-circle-dark" if dark else "Tela-circle-light") + ",breeze-dark,breeze,Adwaita,hicolor")
    for k in SCALES:
        for p in PARTS:
            index += f"\n[{p}@{k}x]\n" + re.search(rf"\[{p}\]\n((?:.+\n)*)", INDEX)[1] + f"Scale={k}\n"; (new / f"{p}@{k}x").symlink_to(p)
    (new / "index.theme").write_text(index)
    old = OUT.with_name(f".Ararya-old-{os.getpid()}")
    if OUT.is_symlink(): OUT.unlink()
    if OUT.exists(): OUT.rename(old)
    new.rename(OUT)
    shutil.rmtree(old, ignore_errors=True)
    print(sum(1 for _ in OUT.rglob("*.svg")))


if __name__ == "__main__":
    main()
