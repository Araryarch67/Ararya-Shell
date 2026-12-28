#!/usr/bin/env bash
# build.sh : builds the Qt style and puts it in ~/.local/lib/qt6/plugins/styles (hyprland.lua points Qt there).
# Also for Qt 5 when its headers are there: some distributions build VLC with it. Qt takes the file that fits the app.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
out="${OUT:-$HOME/.local/lib/qt6/plugins/styles}"; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
# one VERSION NAME : the plugin for that Qt
one() {
    local t="$tmp/$1" m moc=""; mkdir -p "$t"
    for m in "$(pkg-config --variable=libexecdir "Qt$1Core")/moc" "$(pkg-config --variable=host_bins "Qt$1Core")/moc" "$(command -v "moc-qt$1" || true)" "$(command -v moc || true)"; do
        if [ -x "$m" ] && "$m" -v 2>&1 | grep -q "moc $1\."; then moc=$m; break; fi
    done
    [ -n "$moc" ] || { echo "Qt $1 has no moc"; return 1; }
    "$moc" $(pkg-config --cflags-only-I "Qt$1Widgets") ararya.cpp -o "$t/ararya.moc"
    "$moc" $(pkg-config --cflags-only-I "Qt$1Widgets") vlc.h -i -o "$t/vlc.moc"
    g++ -std=c++20 -O2 -fPIC -shared $(pkg-config --cflags "Qt$1Widgets") -I"$t" ararya.cpp -o "$t/$2" $(pkg-config --libs "Qt$1Widgets")
    mkdir -p "$out"; mv "$t/$2" "$out/$2"
}
jobs=()
! pkg-config --exists "Qt5Widgets >= 5.15" || { one 5 ararya5.so & jobs+=($!); }
bad=0; [ "${QT:-6}" != 6 ] || one 6 ararya.so || bad=1
for j in ${jobs[@]+"${jobs[@]}"}; do wait "$j" || echo "   Without the look for Qt 5"; done
exit $bad
