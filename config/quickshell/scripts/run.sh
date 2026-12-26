#!/bin/sh
# the shell itself stays on the main graphics card
unset __NV_PRIME_RENDER_OFFLOAD __VK_LAYER_NV_optimus __GLX_VENDOR_LIBRARY_NAME VK_DRIVER_FILES __EGL_VENDOR_LIBRARY_FILENAMES
# Runs the shell and starts it again when it dies. Three deaths in a row, each within a minute, and it gives up.
# Asking the shell to stop (qs kill, or a normal kill) also ends this script.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/ararya-shell-${HYPRLAND_INSTANCE_SIGNATURE:-0}.lock"
flock -n 9 || { echo "Ararya Shell is already running here"; exit 0; }
# Give memory back quickly: about a third less while nothing happens. Apps started by the shell do not get this.
# thp: in blocks of 2 MB the kernel fills the gaps between small things over the hours, and the shell grew by 100 MB in a day
export MALLOC_CONF=narenas:1,dirty_decay_ms:200,muzzy_decay_ms:0,tcache_max:1024,thp:never,background_thread:true
export QS_DISABLE_CRASH_HANDLER=1       # it only restarts after a crash, and then we would be two
# A settings file that got cut off (full disk, power cut) is put aside and the last good one takes its place
for f in settings.json colors.json; do (
    cd "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell" 2>/dev/null && [ -e $f ] || exit 0
    if python3 -Ic 'import json,sys; json.load(open(sys.argv[1]))' $f 2>/dev/null; then cmp -s $f $f.good || cp $f $f.good; exit 0; fi
    command -v python3 >/dev/null || exit 0
    mv $f $f.broken; [ ! -e $f.good ] || cp $f.good $f
    [ $f != settings.json ] || (sleep 6; notify-send -a "Ararya Shell" "Your settings could not be read" "The last good ones are back. The broken file is settings.json.broken") &
) 9>&-; done
# Apps from Flathub show up in the launcher also when Flatpak arrived after the login
data=${XDG_DATA_DIRS:-/usr/local/share:/usr/share}
for d in /var/lib/flatpak/exports/share "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share"; do
    case ":$data:" in *":$d:"*|*":$d/:"*) ;; *) data=$d:$data;; esac
done
export XDG_DATA_DIRS=$data
deaths=0
while :; do
    born=$(date +%s)
    qs "$@" 9>&-; code=$?
    case $code in 0|130|143) exit 0;; esac
    hyprctl version >/dev/null 2>&1 || exit 0         # the whole session ended
    if [ $(($(date +%s) - born)) -ge 60 ]; then deaths=1; else deaths=$((deaths + 1)); fi
    if [ $deaths -ge 3 ]; then
        hyprctl notify 3 20000 0 "Ararya Shell keeps stopping. In a terminal, run: qs" >/dev/null
        exit 1
    fi
    export ARARYA_BACK=1
    sleep 1
done
