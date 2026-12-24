#!/bin/sh
# qt5ct/qt6ct memantau folder config-nya; menulis ulang file memicu muat ulang
for q in qt5ct qt6ct; do
    f="$HOME/.config/$q/$q.conf"
    [ -f "$f" ] && cp "$f" "$f.tmp" && mv "$f.tmp" "$f"
done
