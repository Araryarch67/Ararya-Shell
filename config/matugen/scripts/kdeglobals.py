#!/usr/bin/env python3
"""Salin warna Matugen.colors ke kdeglobals tanpa menyentuh pengaturan KDE lain."""
import os, re
home = os.path.expanduser("~")
dst = f"{home}/.config/kdeglobals"

def sections(path):
    out, name = {}, ""
    try:
        with open(path) as f:
            for line in f.read().splitlines():
                if line.startswith("["):
                    name = line
                    out.setdefault(name, [])
                elif line.strip():
                    out.setdefault(name, []).append(line)
    except FileNotFoundError:
        pass
    return out

new = sections(f"{home}/.local/share/color-schemes/Matugen.colors")
old = {k: v for k, v in sections(dst).items() if not re.match(r"\[(Colors:|WM\])", k)}
general = [l for l in old.get("[General]", []) if not l.startswith("ColorScheme=")]
old["[General]"] = general + ["ColorScheme=Matugen"]
old.update({k: v for k, v in new.items() if k != "[General]"})
# dibaca KColorSchemeManager; tanpa ini Dolphin memakai Breeze Light
ui = [l for l in old.get("[UiSettings]", []) if not l.startswith("ColorScheme=")]
old["[UiSettings]"] = ui + ["ColorScheme=Matugen"]
with open(dst + ".tmp", "w") as f:
    f.write("\n\n".join("\n".join(([k] if k else []) + v) for k, v in old.items()) + "\n")
os.replace(dst + ".tmp", dst)
