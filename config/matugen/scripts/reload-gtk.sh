#!/bin/sh
# Lets GTK follow new colors. GTK 3 only rereads a theme when its name changes, so two copies take turns
# and open apps change at once. GTK 4 apps read their colors when they start.
mode=${ARARYA_MODE:-dark}
s=org.gnome.desktop.interface
base=adw-gtk3; [ "$mode" = dark ] && base=adw-gtk3-dark
next=Ararya; [ "$(gsettings get $s gtk-theme)" = "'Ararya'" ] && next=Ararya-2
for from in /usr/share/themes /run/current-system/sw/share/themes "${XDG_DATA_HOME:-$HOME/.local/share}/ararya/desktop/share/themes" "${XDG_DATA_HOME:-$HOME/.local/share}/themes"; do [ ! -d "$from/$base" ] || break; done
dir="${XDG_DATA_HOME:-$HOME/.local/share}/themes/$next"
mkdir -p "$dir/gtk-3.0"
{ echo "@import url(\"file://$from/$base/gtk-3.0/gtk.css\");"; cat "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/colors.css"; } > "$dir/gtk-3.0/gtk.css"
printf '[Desktop Entry]\nType=X-GNOME-Metatheme\nName=%s\n' "$next" > "$dir/index.theme"
gsettings set $s color-scheme "prefer-$mode"
gsettings set $s gtk-theme "$next"
# Firefox on Ubuntu is a snap, which reads only its own folder: there it gets the whole theme, colors and font in one file
rev=$(readlink "${ARARYA_SNAP:-/snap}/firefox/current") || exit 0
own="$HOME/snap/firefox/$rev/.config/gtk-3.0"; mark="/* Ararya Shell */"
[ ! -e "$own/gtk.css" ] || grep -qF "$mark" "$own/gtk.css" || exit 0
mkdir -p "$own" && cp -r "$from/$base/gtk-3.0/assets" "$own/" && {
    echo "$mark"; cat "$from/$base/gtk-3.0/gtk.css" "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/colors.css"
    gsettings get $s font-name | sed -n "s/^'\(.*\) [0-9.]*'$/* { font-family: \"\1\"; }/p"
} > "$own/gtk.css"
