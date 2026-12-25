#!/usr/bin/env bash
# Puts a released version of Ararya Shell in your home folder and starts it. Runs in a terminal, so you can follow it.
#   shell-update.sh 1.2.0
set -uo pipefail
from=${ARARYA_REPO:-https://github.com/Araryarch67/Ararya-Shell}
want=${1:-}
hold() { [ -n "${ARARYA_CLI:-}${ARARYA_JOB:-}" ] || { echo "Press Enter to close this window."; read -r _; }; }      # in your own terminal nothing closes
stop() { echo; echo "$1"; echo "Your shell was not updated. ${ARARYA_CLI:+Read the lines above.}"; hold; exit 1; }
[[ $want =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop "That is not a version: $want"
say() { printf '\033[1;36m::\033[0m %s\n' "$*"; }

if pacman -Qq ararya-shell-git >/dev/null 2>&1 && [ -z "${ARARYA_REPO:-}" ]; then
    helper=$(command -v paru || command -v yay) || stop "You installed the package ararya-shell-git. Build its new version, then run ararya-shell-setup."
    say "Updating the package ararya-shell-git"
    "$helper" -S ararya-shell-git || stop "The package could not be updated."
    ararya-shell-setup || stop "Setting it up did not work."
else
    command -v git >/dev/null || stop "This needs git. Install it with: sudo pacman -S git"
    work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
    say "Getting version $want"
    git -c advice.detachedHead=false clone -q --depth 1 --branch "v$want" "$from" "$work/shell" || stop "It could not be downloaded. Is the internet working?"
    [ "$(cat "$work/shell/config/quickshell/VERSION" 2>/dev/null)" = "$want" ] || stop "The download is not version $want."
    ARARYA_UPDATE=1 "$work/shell/install.sh" ${ARARYA_INSTALL_ARGS:-} || stop "The installer stopped. Read the lines above."
fi
say "Starting the new version"
hyprctl reload >/dev/null 2>&1
bash "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/scripts/restart.sh"
[ -n "${ARARYA_CLI:-}" ] || { echo; echo "Done."; }
hold
