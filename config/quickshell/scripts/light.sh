#!/usr/bin/env bash
# Brightness of the screen, for every kind of computer.
#   light.sh pick       name, brightness and maximum of the backlight that belongs to the screen in use
#   light.sh set 40     percent       light.sh up|down       a step, finer when it is dark
# Without a backlight (a desktop computer) it talks to the monitor itself, when ddcutil is installed.
pick() {
    local best="" score=0 d n
    for d in /sys/class/backlight/*; do
        [ -r "$d/max_brightness" ] || continue
        n=1; case "$(cat "$d/type" 2>/dev/null)" in raw) n=2;; platform) n=3;; firmware) n=4;; esac
        [ "$(cat "$d/device/enabled" 2>/dev/null)" != enabled ] || n=$((n + 10))      # the one on a connected panel
        [ "$n" -le "$score" ] || { score=$n; best=$d; }
    done
    printf %s "${best##*/}"
}
case ${1:-} in
    pick) d=$(pick); [ -z "$d" ] || echo "$d $(cat "/sys/class/backlight/$d/brightness" "/sys/class/backlight/$d/max_brightness" | tr '\n' ' ')"; exit;;
    set) to="${2:?}%";; up) to=5%+;; down) to=5%-;; *) exit 2;;
esac
d=$(pick)
if [ -n "$d" ]; then
    if [ "$1" = set ]; then exec brightnessctl -q -d "$d" set "$to"; else exec brightnessctl -q -d "$d" -e4 -n2 set "$to"; fi
fi
command -v ddcutil >/dev/null || exit 0
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/ararya-ddc.lock"; flock -n 9 || exit 0          # monitors answer slowly
case $1 in set) ddcutil setvcp 10 "$2";; up) ddcutil setvcp 10 + 10;; down) ddcutil setvcp 10 - 10;; esac >/dev/null 2>&1
