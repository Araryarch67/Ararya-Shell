#!/usr/bin/env bash
# One picture out of every moving wallpaper, for previews, colors and the transition. Prints "file<TAB>picture".
# stills.sh FOLDER FILE...
set -uo pipefail
to=$1; shift; mkdir -p "$to"
for f; do
    [ -f "$f" ] || continue
    out=$to/$(printf %s "$f" | md5sum | cut -c1-32).jpg
    if [ ! -s "$out" ] || [ "$f" -nt "$out" ]; then
        # the most typical of the first pictures: a film often starts black
        nice -n 10 ffmpeg -nostdin -loglevel error -y -i "$f" -map 0:v:0 -vf "thumbnail=60,scale='min(3840,iw)':-2" -frames:v 1 -q:v 2 -update 1 "$out.new.jpg" < /dev/null 2> /dev/null && [ -s "$out.new.jpg" ] && mv "$out.new.jpg" "$out" || { rm -f "$out.new.jpg"; continue; }
    fi
    printf '%s\t%s\n' "$f" "$out"
done
