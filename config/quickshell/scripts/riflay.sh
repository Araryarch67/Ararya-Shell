#!/usr/bin/env bash
# Riflay, the music player: the package of its latest release on GitHub, checked against its checksum.
#   riflay.sh have      exit 0 when it is there
#   riflay.sh install   in a terminal, asks before it installs
set -uo pipefail
from=${ARARYA_RIFLAY:-https://github.com/Araryarch67/Riflay/releases/latest/download}
file=Riflay-linux-x86_64.pkg.tar.zst
have() { command -v riflay >/dev/null; }
install_it() {
    have && { echo "Riflay is already here."; return; }
    [ "$(uname -m)" = x86_64 ] || { echo "There is no Riflay for this kind of processor."; return 1; }
    echo "Riflay plays your own music and YouTube Music, with synced lyrics."
    echo "This will:"; printf '  - %s\n' "download its latest release from github.com/Araryarch67/Riflay (about 45 MB)" "check it against the checksum of that release" "install it with pacman, which asks for your password"; echo
    read -rp "Continue? [Y/n] " yes || yes=n
    case "$yes" in [nN]*) echo "Nothing was changed."; return;; esac
    local dir want; dir=$(mktemp -d) || return 1
    trap 'rm -rf "$dir"' RETURN
    curl -fL --proto '=https,file' --retry 2 -# -o "$dir/$file" "$from/$file" || { echo "The download did not work. Are you online?"; return 1; }
    want=$(curl -fsSL --proto '=https,file' --retry 2 "$from/SHA256SUMS-linux" | awk -v f="$file" '$2 == f || $2 == "*" f { print $1 }')
    if [ -z "$want" ] || [ "$(sha256sum "$dir/$file" | cut -d' ' -f1)" != "$want" ]; then echo "The file does not match its checksum, so it was not installed."; return 1; fi
    echo "The checksum is right."
    sudo pacman -U "$dir/$file" || { echo; echo "Not finished. If a package was not found, update first with: sudo pacman -Syu"; return 1; }
    echo; echo "Done. Riflay is in the launcher."
}
case "${1:-}" in
    have) have ;;
    install) install_it; code=$?; echo; read -rp "Press Enter to close " || true; exit $code ;;
    *) echo "riflay.sh have|install"; exit 2 ;;
esac
