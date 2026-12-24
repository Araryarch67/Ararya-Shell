#!/bin/sh
# save.sh GAMBAR lebar:tinggi:x:y save|copy
# Potong gambar beku, salin ke clipboard, dan simpan kalau diminta.
dir="$HOME/Pictures/Screenshots"
if [ "$3" = copy ]; then file="$1.png"; else mkdir -p "$dir"; file="$dir/$(date +%Y%m%d-%H%M%S).png"; fi
if ffmpeg -v error -n -i "$1" -vf "crop=$2" -frames:v 1 "$file" && wl-copy --type image/png < "$file"; then
    rm -f "$1"
    if [ "$3" = copy ]; then
        notify-send -h "string:image-path:$file" "Screenshot copied" "Ready to paste"
        sleep 10; rm -f "$file"
    else
        open=$(notify-send -A default=Open -h "string:image-path:$file" "Screenshot copied" "Saved in Pictures/Screenshots. Click to open.")
        [ "$open" = default ] && xdg-open "$file"
    fi
else
    rm -f "$1"
    notify-send -u critical "Screenshot failed"
fi
