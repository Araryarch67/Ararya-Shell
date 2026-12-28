#!/usr/bin/env bash
# Lock the screen with the Ararya lock screen; hyprlock takes over if it cannot start or crashes.
# Needs misc.allow_session_lock_restore in hyprland.lua for the takeover after a crash.
# The look is chosen in Ararya Shell Settings > Lock screen; nothing chosen means the built-in one.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/ararya-lock.pid"
flock -n 9 || exit 0      # already locked
export ARARYA_LOCK_WALLPAPER="$(timeout 1 qs ipc call wallpaper get 2>/dev/null)"
timeout 1 qs ipc call wallpaper hold true >/dev/null 2>&1      # a moving wallpaper stands still meanwhile
trap 'timeout 1 qs ipc call wallpaper hold false >/dev/null 2>&1' EXIT
# programs from Nix check your password with rules of their own
[ ! -e /etc/pam.d/ararya-lock ] || export ARARYA_LOCK_PAM=ararya-lock
look="${XDG_DATA_HOME:-$HOME/.local/share}/ararya/qylock"
name=$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/ararya-lock/theme" 2>/dev/null)
if [[ $name =~ ^[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)?$ && -f $look/themes/$name/Main.qml ]]; then
    ARARYA_LOCK_THEME="$look/themes/$name" QML_XHR_ALLOW_FILE_READ=1 \
        QML2_IMPORT_PATH="$look/quickshell-lockscreen/imports${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}" \
        qs -p "$HOME/.config/ararya-lock" 9>&- && exit 0
fi
qs -p "$HOME/.config/ararya-lock" 9>&- && exit 0
hyprlock --immediate-render --no-fade-in
