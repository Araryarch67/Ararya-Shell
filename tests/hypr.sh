#!/usr/bin/env bash
# The Hyprland config in its parts, read by Hyprland itself: it is accepted, a mistake is named where it was made,
# and one broken file leaves the others alone.
set -euo pipefail
H=${HYPR:-}; [ -n "$H" ] || { H=${SCRIPTS:-$HOME/.config/quickshell/scripts}/../../hypr; [ -e "$H" ] || H=$HOME/.config/hypr; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; cat "$T/said"; exit 1; }
command -v Hyprland >/dev/null || { echo "skipped, Hyprland is not installed"; exit 0; }
C=$T/hypr
# Hyprland 0.57 crashes when its checker cleans up a config with timers, so the check goes without them. On one line, so the numbers stay
fresh() {
    rm -rf "$T/hypr"; mkdir "$C"; cp "$H"/*.lua "$C/"; cp -r "$H/parts" "$C/"; rm -f "$C"/*-data.lua "$C/colors.lua" "$C/custom.lua" "$C/check.lua"
    { printf 'hl.timer = function() return setmetatable({}, { __index = function() return function() end end }) end '; cat "$H/hyprland.lua"; echo; echo "io.open('$T/end', 'w'):close()"; } > "$C/check.lua"
}
look() { rm -f "$T/end"; XDG_RUNTIME_DIR=$T HYPRLAND_INSTANCE_SIGNATURE='' timeout 20 Hyprland --verify-config -c "$C/check.lua" 2>&1 | sed -n '/Config parsing result/,$p' > "$T/said" || true; }
# breaks FILE EXTRA-LINE WORDS: adds the line at the end of the file, and that place must be named
breaks() {
    fresh; echo "$2" >> "$C/$1"; look
    grep -qF "hypr/$1:$(wc -l < "$C/$1"): " "$T/said" && grep -qF "$3" "$T/said" || no "$4"
    if grep -qE '/(gui|shortcuts|where)\.lua:' "$T/said"; then no "$4: blames the wrong file"; fi
    [ -e "$T/end" ] && ok "$4" || no "$4: the rest did not load"
}
fresh; look; grep -qi "config ok" "$T/said" && ok "Hyprland accepts it" || no "the config"
breaks parts/rules/dialogs.lua 'hl.window_rule({ match = { class = "a" }, nonsense = true })' nonsense "a wrong window rule"
breaks parts/binds/apps/programs.lua 'hl.bind("SUPER + NOPE", hl.dsp.exec_cmd("true"))' "Unknown key" "a key that does not exist"
breaks parts/env/qt.lua 'hl.env({})' "must be a string" "a wrong environment variable"
breaks parts/look/gaps.lua 'hl.config({ general = { nonsense = 1 } })' nonsense "a setting that does not exist"
breaks parts/input/mouse.lua 'local x = = 1' unexpected "a typing mistake"
for f in custom colors gui-data shortcuts-data displays-data apps-data cursor-data wheel-data; do
    fresh; printf 'return {\n    a = = 1 }\n' > "$C/$f.lua"; look
    grep -qF "$f.lua:2: " "$T/said" && [ -e "$T/end" ] || no "a broken $f.lua is reported"
done; ok "a broken file of the shell or of yours is reported, not hidden"
fresh; rm "$C/parts/look/blur.lua"; look
grep -qF "hypr/parts/look/blur.lua:1: this file is missing" "$T/said" && [ "$(wc -l < "$T/said")" -lt 12 ] && ok "a file that is gone is named" || no "a missing file"
# every file is loaded by the list of its folder, and every name in a list is a file
( cd "$C/parts"; for f in $(find . -name '*.lua' ! -name init.lua ! -name common.lua); do d=$(dirname "$f"); l=$d/init.lua; [ "$d" != . ] || l=../hyprland.lua; grep -q "^    \"$(basename "$f" .lua)\"," "$l" || { echo "$f is in no list"; exit 1; }; done ) && ok "no file is forgotten" || no "a list"
fresh; echo 'hl.bind(require("parts.common").mod .. " + F12", hl.dsp.exec_cmd("true"), { description = "Mine: a test" })' > "$C/custom.lua"; look
grep -qi "config ok" "$T/said" && ok "changes of your own in custom.lua" || no "custom.lua"
