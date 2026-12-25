#!/usr/bin/env bash
# Builds the Qt style and puts it in ~/.local/lib/qt6/plugins/styles (hyprland.lua points Qt there)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
out="${OUT:-$HOME/.local/lib/qt6/plugins/styles}"; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
"$(pkg-config --variable=libexecdir Qt6Core)/moc" $(pkg-config --cflags-only-I Qt6Widgets) ararya.cpp -o "$tmp/ararya.moc"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" $(pkg-config --cflags-only-I Qt6Widgets) vlc.h -i -o "$tmp/vlc.moc"
g++ -std=c++20 -O2 -fPIC -shared $(pkg-config --cflags Qt6Widgets) -I"$tmp" ararya.cpp -o "$tmp/ararya.so" $(pkg-config --libs Qt6Widgets)
mkdir -p "$out"; mv "$tmp/ararya.so" "$out/ararya.so"
