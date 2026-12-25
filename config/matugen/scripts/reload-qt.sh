#!/bin/sh
# qt5ct and qt6ct watch the folder of their settings; writing the file again makes open apps reload it
for q in qt5ct qt6ct; do
    f="$HOME/.config/$q/$q.conf"
    [ -f "$f" ] && cp "$f" "$f.tmp" && mv "$f.tmp" "$f"
done
# our folders and line icons in the new colors
icons="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/scripts/icons.py"
[ ! -e "$icons" ] || python3 -I "$icons" >/dev/null 2>&1
s="org.gnome.desktop.interface icon-theme"
case $(gsettings get $s 2>/dev/null) in "'Tela-circle"*|"'Adwaita'") gsettings set $s Ararya;; esac
exit 0
