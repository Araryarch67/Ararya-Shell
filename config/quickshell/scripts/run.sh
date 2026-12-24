#!/bin/sh
# Runs the shell and starts it again when it dies. Three deaths in a row, each within a minute, and it gives up.
# Asking the shell to stop (qs kill, or a normal kill) also ends this script.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/ararya-shell-${HYPRLAND_INSTANCE_SIGNATURE:-0}.lock"
flock -n 9 || { echo "Ararya Shell is already running here"; exit 0; }
export QS_DISABLE_CRASH_HANDLER=1       # it only restarts after a crash, and then we would be two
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
