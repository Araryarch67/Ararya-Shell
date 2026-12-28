#!/usr/bin/env bash
# The look of Windows programs, on a made-up Windows folder
set -uo pipefail
S=$(realpath "${SCRIPTS:-$HOME/.config/quickshell/scripts}"); T=$(mktemp -d); trap 'kill $W 2>/dev/null; rm -rf "$T"' EXIT; W=; bad=0; P=$T/.wine
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; bad=1; }
mkdir -p "$P"; echo '{"bg":"#0b141a","container":"#182127","surface":"#222b32","hover":"#2d363d","text":"#dae4ec","dim":"#8193a1","accent":"#51dbcc","accentText":"#003732"}' > "$T/colors"
z=$(python3 -c 'print(",".join(["f5","ff","ff","ff"]+["00"]*12+["90","01"]+["00"]*10+["54","00"]+["00"]*62))')
printf 'WINE REGISTRY Version 2\n\n[Control Panel\\\\Colors] 1\n"Window"="255 255 255"\n"Mine"="1 2 3"\n\n[Control Panel\\\\Desktop\\\\WindowMetrics] 1\n"MenuFont"=hex:%s\n\n[Software\\\\Secret] 1\n"Token"="keep"\n' "$z" > "$P/user.reg"
printf 'WINE REGISTRY Version 2\n\n[Software\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\\\\FontSubstitutes] 1\n"MS Shell Dlg"="Tahoma"\n' > "$P/system.reg"; cp "$P/user.reg" "$T/u"; cp "$P/system.reg" "$T/s"
w() { env -u WINEPREFIX -u XDG_DATA_HOME HOME="$T" XDG_RUNTIME_DIR="$T" ARARYA_COLORS="$T/colors" python3 -I "$S/winlook.py" "$@"; }
(cd "$T" && mkdir -p "$(stat -c 'server-%D-' "$P")$(printf %x "$(stat -c %i "$P")")" && cd server-* && exec sleep 60) & W=$!; sleep .3
w on "" --now; cmp -s "$P/user.reg" "$T/u" && ok "a folder in use is left alone" || no "in use"
w on "" & X=$!; sleep .5; kill $W; wait $X; grep -q '^"Window"="24 33 39"' "$P/user.reg" && grep -q '"Hilight"="81 219 204"' "$P/user.reg" && ok "and gets its colors once the program ended" || no "after"
grep -q '^"Mine"="1 2 3"' "$P/user.reg" && grep -q '^"Token"="keep"' "$P/user.reg" && ok "everything else stays" || no "else"
sed -i 's/#182127/#ffffff/' "$T/colors"; w on "" --now; grep -q '^"Window"="255 255 255"' "$P/user.reg" && [ "$(grep -c '^"Window"=' "$P/user.reg")" = 1 ] && ok "follows the colors" || no "follows"
w off --now; diff <(grep '^"' "$P/user.reg" | sort) <(grep '^"' "$T/u" | sort) && diff <(sort "$P/system.reg") <(sort "$T/s") && [ ! -e "$P/.ararya-look.json" ] && ok "off: as it was" || no "off"
exit $bad
