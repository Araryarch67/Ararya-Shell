#!/bin/sh
# Choose an area; it goes into ~/Pictures/Screenshots and the clipboard. "salin": only the clipboard, "full": the whole screen in use.
# Uses the frozen screen of the shell; slurp is only for when the shell is not running.
p=$(xdg-user-dir PICTURES 2>/dev/null); [ -n "$p" ] && [ "$p" != "$HOME" ] || p="$HOME/Pictures"      # the folder has another name in other languages
dir="$p/Screenshots"
file="$dir/$(date +%Y%m%d-%H%M%S).png"
keep() {
    mkdir -p "$dir"
    if "$@" "$file" && wl-copy --type image/png < "$file"; then notify-send -i "$file" "Screenshot copied" "Saved in ${file#"$HOME"/}"
    else notify-send -u critical "Screenshot failed"; fi
}
case ${1:-} in
    full) keep grim -o "$(hyprctl monitors | awk '/^Monitor/ { m = $2 } /focused: yes/ { print m }')"; exit;;
    salin) qs ipc call screenshot copy 2>/dev/null && exit 0; area=$(slurp) || exit 0; grim -g "$area" - | wl-copy; exit;;
esac
qs ipc call screenshot area 2>/dev/null && exit 0
area=$(slurp) || exit 0
keep grim -g "$area"
