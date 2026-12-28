#!/usr/bin/env bash
# After a real installation on another distribution: are the programs there, and do they start as far as they can without a screen?
set -uo pipefail
d=$HOME/.local/share/ararya/desktop; [ "${WAY:-native}" != nix ] || { export PATH=$d/bin:/usr/local/bin:$PATH; . "$d/share/ararya/env"; }
bad=0; t() { if "${@:2}" > /tmp/programs.log 2>&1; then echo "ok   $1"; else echo "FAIL $1"; tail -8 /tmp/programs.log; bad=1; fi; }
t "Quickshell starts" qs --version
t "Hyprland starts" Hyprland --version
v=$(Hyprland --version 2>/dev/null | sed -n 's/^Hyprland v\{0,1\}\([0-9.]*\).*/\1/p' | head -1); t "Hyprland ${v:-?} reads Lua" test "$(printf '%s\n0.57\n' "${v:-0}" | sort -V | head -1)" = 0.57
for p in kitty matugen jq grim slurp wl-copy; do t "$p" command -v $p; done
t "the shell is in place" test -e "$HOME/.config/quickshell/shell.qml"
t "Python finds NetworkManager" python3 -c 'import gi; gi.require_version("NM", "1.0"); from gi.repository import NM'
t "the packages are known" pacman -T hyprland quickshell kitty
t "the icons" sh -c 'fc-list "Material Symbols Rounded" | grep -q .'
t "a session to choose" sh -c 'ls /usr/share/wayland-sessions/*.desktop | grep -Eq "hyprland|ararya"'
# loads every module of Qt that the shell imports
cat > /tmp/imports.qml <<'Q'
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import QtMultimedia
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pam
ShellRoot { Timer { running: true; interval: 200; onTriggered: { console.warn("ALL-THERE"); Qt.quit(); } } }
Q
mkdir -pm700 /tmp/run-rara; XDG_RUNTIME_DIR=/tmp/run-rara QT_QPA_PLATFORM=offscreen timeout 20 qs -p /tmp/imports.qml > /tmp/imports.log 2>&1; t "the parts of Qt" grep -q ALL-THERE /tmp/imports.log; grep -q ALL-THERE /tmp/imports.log || tail -8 /tmp/imports.log
exit $bad
