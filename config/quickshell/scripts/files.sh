#!/usr/bin/env bash
# What Dolphin's menu can do with files (data/kio/servicemenus)
set -uo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); what=${1:-}; shift
tell() { notify-send -a "Files" "$@"; }
case $what in
    look) qs ipc call look file "$1" ;;
    wallpaper) qs ipc call wallpaper choose "$1" ;;
    text)
        words=$(tesseract "$1" - 2>/dev/null | sed '/^[[:space:]]*$/d')
        if [ -n "$words" ]; then printf %s "$words" | wl-copy; tell "Text copied" "$(head -c 200 <<< "$words")"; else tell "No text found" "$(basename "$1")"; fi ;;
    font)
        out=$(python3 -I "$here/fonts.py" install "$@" | tail -1)
        python3 -Ic 'import json,sys; d=json.loads(sys.argv[1]); print(d.get("error") or "The font is ready to use")' "$out" 2>/dev/null | { read -r line; tell "Fonts" "${line:-That did not work}"; } ;;
    nvim) [ -d "$1" ] && exec kitty --directory "$1" nvim . ; exec kitty --directory "$(dirname "$1")" nvim "$@" ;;
esac
