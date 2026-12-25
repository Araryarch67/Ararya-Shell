#!/usr/bin/env bash
# Small copies of the wallpapers, so that they show at once while you go through them, and one sharp picture out of
# every moving one, for colors and the transition. Prints "file<TAB>sharp picture<TAB>small copy".
# stills.sh FOLDER FILE...
set -uo pipefail
export to=$1; shift; mkdir -p "$to"
one() {
    local f=$1 name out small still
    [ -f "$f" ] || return 0
    name=$(printf %s "$f" | md5sum | cut -c1-32); small=$to/$name.small.jpg; still=$f
    make() { nice -n 10 ffmpeg -nostdin -noautorotate -loglevel error -y -i "$1" -map 0:v:0 -vf "$3" -frames:v 1 -q:v 2 -update 1 "$2.new.jpg" < /dev/null 2> /dev/null && [ -s "$2.new.jpg" ] && mv "$2.new.jpg" "$2" || { rm -f "$2.new.jpg"; return 1; }; }
    case ${f,,} in *.mp4 | *.m4v | *.webm | *.mkv | *.mov | *.gif)
        still=$to/$name.jpg
        # the most typical of the first pictures: a film often starts black
        if [ ! -s "$still" ] || [ "$f" -nt "$still" ]; then make "$f" "$still" "thumbnail=60,scale='min(3840,iw)':-2" || return 0; fi ;;
    esac
    if [ ! -s "$small" ] || [ "$f" -nt "$small" ]; then make "$still" "$small" "scale='min(1280,iw)':-2" || small=$still; fi
    printf '%s\t%s\t%s\n' "$f" "$still" "$small"
}
export -f one
# three at a time
[ $# = 0 ] || printf '%s\0' "$@" | xargs -0 -n1 -P3 bash -c 'one "$1"' _
