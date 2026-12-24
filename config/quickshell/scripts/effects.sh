#!/bin/sh
# effects.sh off|on|again    blur and shadows of Hyprland, for battery saving. Remembers how they were.
keep="${XDG_RUNTIME_DIR:-/tmp}/ararya-effects-${HYPRLAND_INSTANCE_SIGNATURE:-0}"
put() { hyprctl eval "hl.config({ decoration = { $1 = { enabled = $2 } } })" >/dev/null; }
is() { hyprctl getoption "decoration:$1:enabled" -j | grep -qE '"(int|bool)": *(1|true)' && echo true || echo false; }
case "$1" in
    again) rm -f "$keep"; set -- off;;            # the config was read again, so what we kept is old
esac
case "$1" in
    off) [ -e "$keep" ] || echo "$(is blur) $(is shadow)" > "$keep"; put blur false; put shadow false;;
    on) [ -e "$keep" ] || exit 0; read -r blur shadow < "$keep"; put blur "$blur"; put shadow "$shadow"; rm -f "$keep";;
esac
