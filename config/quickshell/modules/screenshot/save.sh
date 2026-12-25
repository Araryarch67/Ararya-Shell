#!/bin/sh
# save.sh PICTURE width:height:x:y save|copy    an empty area means the picture is finished already
# Cuts the still picture, copies it, and keeps it when asked to.
p=$(xdg-user-dir PICTURES 2>/dev/null); [ -n "$p" ] && [ "$p" != "$HOME" ] || p="$HOME/Pictures"      # the folder has another name in other languages
dir="$p/Screenshots"
if [ "$3" = copy ]; then file="$1.png"; else mkdir -p "$dir"; file="$dir/$(date +%Y%m%d-%H%M%S).png"; fi
if { if [ -n "$2" ]; then ffmpeg -v error -n -i "$1" -vf "crop=$2" -frames:v 1 "$file"; else cp "$1" "$file"; fi; } && wl-copy --type image/png < "$file"; then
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
