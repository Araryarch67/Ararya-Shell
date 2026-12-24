#!/bin/sh
# Pilih area, simpan ke ~/Pictures/Screenshots, dan salin ke clipboard. Esc untuk batal.
# Memakai layar beku dari Ararya Shell; slurp hanya cadangan kalau shell tidak berjalan.
if [ "$1" = salin ]; then qs ipc call screenshot copy 2>/dev/null && exit 0; grim -g "$(slurp)" - | wl-copy; exit; fi
qs ipc call screenshot area 2>/dev/null && exit 0
area=$(slurp) || exit 0
dir="$HOME/Pictures/Screenshots"
file="$dir/$(date +%Y%m%d-%H%M%S).png"
mkdir -p "$dir"
if grim -g "$area" "$file" && wl-copy --type image/png < "$file"; then
    notify-send -i "$file" "Screenshot copied" "Saved in ~/Pictures/Screenshots/${file##*/}"
else
    notify-send -u critical "Screenshot failed"
fi
