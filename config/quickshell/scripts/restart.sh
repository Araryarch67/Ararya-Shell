#!/usr/bin/env bash
# the shell itself stays on the main graphics card
unset __NV_PRIME_RENDER_OFFLOAD __VK_LAYER_NV_optimus __GLX_VENDOR_LIBRARY_NAME VK_DRIVER_FILES __EGL_VENDOR_LIBRARY_FILENAMES
# Stops the shell on this screen and starts it again through run.sh.
[ -n "${WAYLAND_DISPLAY:-}" ] || { echo "No desktop here"; exit 1; }
mine() { for p in $(pgrep -u "$(id -u)" -x 'qs|quickshell|[.]quickshell-wra'); do
    tr '\0' '\n' 2>/dev/null < "/proc/$p/environ" | grep -qxF "WAYLAND_DISPLAY=$WAYLAND_DISPLAY" || continue
    tr '\0' '\n' < "/proc/$p/cmdline" | sed 1d | grep -qE '^(ipc|-p|--path|-c|--config|log|list|kill)$' && continue      # another program built with Quickshell
    echo "$p"; done 2>/dev/null; }
old=$(mine)
[ -z "$old" ] || kill $old
for _ in $(seq 40); do [ -n "$(mine)" ] || break; sleep .1; done
sleep .5
hyprctl dispatch 'hl.dsp.exec_cmd("~/.config/quickshell/scripts/run.sh")' >/dev/null
