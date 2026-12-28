#!/usr/bin/env bash
# The stand-in for systemd that systems without it get: services, timers, ports. In a folder of its own.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); mkdir -p "$T"/{bin,run,home}; unset HYPRLAND_INSTANCE_SIGNATURE
export HOME=$T/home XDG_RUNTIME_DIR=$T/run XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/state PATH=$T/bin:$PATH T; U=$XDG_CONFIG_HOME/systemd/user; mkdir -p "$U"
for p in systemctl systemd-run journalctl timedatectl hostnamectl systemd-ac-power systemd-inhibit; do ln -s "$S/compat/services" "$T/bin/$p"; done
trap 'for p in "$T"/run/ararya-units/*.json; do [ ! -e "$p" ] || systemctl --user stop "$(basename "$p" .json)" || true; done; rm -rf "$T"' EXIT
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -n 5 "$T"/run/ararya-units/*.log; exit 1; }
s() { systemctl --user "$@"; }; unit() { printf '[Service]\n%s\n[Install]\nWantedBy=default.target\n' "$2" > "$U/$1"; }
unit ararya-a.service $'Environment="W=a b" "X=100%%"\nExecStart="/bin/sh" "-c" "echo got $$W $$X; sleep 300 & sleep 300"'
s start ararya-a; [ "$(s is-active ararya-a)" = active ] || no start; sleep .2; journalctl --user -u ararya-a -n 5 -o cat | grep -qx "got a b 100%" || no "its words"
ok "a service starts and says something"
s stop ararya-a; [ "$(s is-active ararya-a || true)" = inactive ] && ! pgrep -f "^sleep 300$" -u "$(id -u)" -s 0 >/dev/null || no stop; s is-active -q ararya-a && no "exit code" || ok "it ends with everything it started"
unit ararya-b.service $'ExecStart=/bin/sh -c "echo x >> $T/runs; sleep 1.2; exit 1"\nRestart=on-failure\nRestartSec=0'; T=$T s start ararya-b; sleep 3.2; [ "$(wc -l < "$T/runs")" -ge 2 ] && ok "one that fails starts again" || no restart; s stop ararya-b
s start nothing 2>/dev/null && no "a unit that is not there" || true
s enable -q ararya-a; [ "$(s is-enabled ararya-a)" = enabled ] || no enable; s default; [ "$(s is-active ararya-a)" = active ] && ok "what is turned on starts at the login" || no default; s disable --now ararya-a; [ "$(s is-enabled ararya-a || true)" = disabled ] || no disable
systemd-run --user --quiet --collect --unit once --working-directory "$T" --setenv=Q=7 -p KillMode=mixed -- sh -c 'echo $Q $PWD > out; sleep 100'; sleep .3; [ "$(cat "$T/out")" = "7 $T" ] && s is-active -q once && ok "a program is started as a service" || no systemd-run; s stop once
# the times that Ararya Dev uses
python3 - "$S/compat/services" <<'Q' && ok "timers know when" || no timer
import datetime as d, importlib.machinery, importlib.util, sys
sys.dont_write_bytecode = True; l = importlib.machinery.SourceFileLoader("x", sys.argv[1]); m = importlib.util.module_from_spec(importlib.util.spec_from_loader("x", l)); l.exec_module(m)
t = d.datetime(2026, 12, 28, 23, 58, 30); n = lambda r, a=True: str(m.slot(r, t, a))[5:16]
assert [n("*-*-* *:*:00"), n("*-*-* *:0/5:00"), n("hourly"), n("daily"), n("weekly"), n("daily", False), n("weekly", False)] == ["12-28 23:59", "12-29 00:00", "12-29 00:00", "12-29 00:00", "01-04 00:00", "12-28 00:00", "12-28 00:00"]
Q
# a port of the system, as root would open it
E=$T/etc; mkdir "$E"; printf '[Socket]\nListenStream=127.0.0.1:18480\nListenStream=[::1]:18480\n' > "$U/ararya-p.socket"; printf '[Service]\nExecStart=/usr/lib/systemd/systemd-socket-proxyd --exit-idle-time=5min 127.0.0.1:18481\n' > "$U/ararya-p.service"
echo hello > "$T/page"; python3 -m http.server -d "$T" -b 127.0.0.1 18481 >/dev/null 2>&1 & w=$!; s start ararya-p.socket; for _ in $(seq 30); do curl -s http://127.0.0.1:18481/page >/dev/null && break; sleep .1; done
[ "$(curl -s http://127.0.0.1:18480/page)" = hello ] && [ "$(curl -s 'http://[::1]:18480/page')" = hello ] && ok "a port is handed on" || no port; kill $w; s stop ararya-p.socket; curl -s http://127.0.0.1:18480/page && no "the port stays open" || true
timedatectl list-timezones | grep -qx Asia/Jakarta && [ -n "$(timedatectl show -P Timezone)" ] && [ "$(hostnamectl hostname)" = "$(uname -n)" ] && [ "$(systemd-inhibit --what=sleep --who=x echo hi)" = hi ] && ok "time zone, name, and staying awake" || no "the small ones"
