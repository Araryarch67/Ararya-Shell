#!/usr/bin/env bash
# VPN with a real NetworkManager and real WireGuard, in a network of its own: nothing of this computer is touched
set -uo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; way=${1:-}      # "here": with the NetworkManager of this computer, for test machines only
if [ -z "$way" ]; then
    for p in NetworkManager nmcli dbus-daemon openssl ip; do command -v $p >/dev/null || { echo "skip $p is not here"; exit 0; }; done
    unshare -Urnm true 2>/dev/null || { echo "skip no namespaces for users here"; exit 0; }
    SCRIPTS=$(realpath "$S") timeout -k 2 100 unshare -Urnm --kill-child --propagation private bash "$(realpath "$0")" inside; exit
fi
T=$(mktemp -d); trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT; bad=0
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -4 "$T/said" | cut -c1-700; bad=1; }
if [ "$way" = inside ]; then as=env
mount -t tmpfs none /run; mkdir -p /run/dbus /run/NetworkManager "$T/conf"; mount -t tmpfs none /etc/NetworkManager/system-connections; mount -t tmpfs none /etc/NetworkManager/conf.d; export ARARYA_ROOT=env; mount -t tmpfs none /var/lib/NetworkManager; mount -t sysfs sysfs /sys; ip link set lo up
cat > "$T/bus" <<'X'
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>system</type><listen>unix:path=/run/dbus/system_bus_socket</listen><auth>EXTERNAL</auth><policy context="default"><allow user="*"/><allow own="*"/><allow send_destination="*" eavesdrop="true"/><allow send_type="method_call"/><allow send_type="signal"/><allow send_type="error"/><allow send_type="method_return"/><allow receive_type="method_call"/><allow receive_type="signal"/><allow receive_type="error"/><allow receive_type="method_return"/></policy></busconfig>
X
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/run/dbus/system_bus_socket
dbus-daemon --config-file="$T/bus" --nofork 2>/dev/null &
for _ in $(seq 30); do [ -S /run/dbus/system_bus_socket ] && break; sleep .1; done
printf '[main]\nauth-polkit=false\nplugins=keyfile\nrc-manager=unmanaged\n[keyfile]\nunmanaged-devices=*,except:type:ethernet\n' > "$T/nm.conf"
NetworkManager --no-daemon --config="$T/nm.conf" --config-dir=/etc/NetworkManager/conf.d --state-file="$T/s" --intern-config="$T/i" > "$T/nm.log" 2>&1 &
for _ in $(seq 40); do nmcli general >/dev/null 2>&1 && break; sleep .2; done
else as=sudo; fi
key() { openssl genpkey -algorithm X25519 -outform DER | tail -c 32 | base64; }
pub() { { printf '\x30\x2e\x02\x01\x00\x30\x05\x06\x03\x2b\x65\x6e\x04\x22\x04\x20'; base64 -d <<< "$1"; } | openssl pkey -inform DER -pubout -outform DER | tail -c 32 | base64; }
A=$(key); B=$(key); C=$(key)
server() { $as tee /etc/NetworkManager/system-connections/srv.nmconnection >/dev/null <<X
[connection]
id=srv
uuid=11111111-1111-1111-1111-111111111111
type=wireguard
interface-name=srv
autoconnect=false
[wireguard]
listen-port=51820
private-key=$A
[wireguard-peer.$(pub "$1")]
allowed-ips=10.9.0.2/32;
[ipv4]
method=manual
address1=10.9.0.1/24
[ipv6]
method=disabled
X
$as chmod 600 /etc/NetworkManager/system-connections/srv.nmconnection; $as nmcli connection reload; $as nmcli connection up srv >/dev/null 2>&1; }
conf() { printf '[Interface]\nPrivateKey = %s\nAddress = 10.9.0.2/32\nDNS = 10.9.0.1\n\n[Peer]\nPublicKey = %s\nAllowedIPs = 10.9.0.0/24\nEndpoint = 127.0.0.1:%s\n' "$1" "$(pub "$A")" "$2" > "$3"; }
shut=; server "$B" || shut=1; conf "$B" 51820 "$T/My office (Jakarta) 2026.conf"; conf "$C" 51999 "$T/dead.conf"; echo hello > "$T/letter.conf"; printf 'client\nremote 127.0.0.1\n' > "$T/work.ovpn"
mkfifo "$T/in"; python3 -I "$S/net.py" serve < "$T/in" > "$T/said" 2> "$T/err" & exec 7> "$T/in"
say() { echo "$1" >&7; }
wait_for() { for _ in $(seq "${2:-60}"); do python3 -I - "$T/said" "$1" <<'P' && return 0
import json, sys
l = [json.loads(x) for x in open(sys.argv[1]) if x.endswith("\n")]
v = [m["vpn"] for m in l if "vpn" in m]; r = [m["result"] for m in l if "result" in m]; st = next((m["state"] for m in reversed(l) if m.get("state")), {"saved": []}); vpn = {s["name"]: s for s in st["saved"]}
try: sys.exit(not eval(sys.argv[2]))
except (KeyError, IndexError): sys.exit(1)
P
sleep .25; done; return 1; }
id_of() { nmcli -g connection.uuid connection show "$1"; }
O="My office (Jakarta) 2026"
say "{\"do\":\"import\",\"path\":\"$T/$O.conf\"}"; wait_for 'v[-1]["ok"] and vpn["'"$O"'"]["tunnel"]["kind"] == "wireguard"' && ok "a file with a long name and spaces" || no "import"
[ "$(nmcli -g connection.autoconnect connection show "$O")" = no ] && wait_for 'not vpn["'"$O"'"]["on"]' && ok "it waits for its switch" || no "waits"
say "{\"do\":\"import\",\"path\":\"$T/$O.conf\"}"; wait_for 'len([1 for x in v if x["ok"]]) == 2' && ok "a second one of the same name" || no "twice"
U=$(nmcli -t -f UUID,NAME connection show | grep office | head -1 | cut -d: -f1)
if [ -n "$shut" ]; then      # NetworkManager may not touch them yet, as on Ubuntu for servers
    say "{\"do\":\"up\",\"uuid\":\"$U\"}"; wait_for 'r[-1]["why"] == "timeout"' 160 && nmcli connection up srv >/dev/null && ok "lets NetworkManager have VPNs" || no "let in"; fi
say "{\"do\":\"up\",\"uuid\":\"$U\"}"; wait_for 'r[-1]["ok"] and r[-1]["vpn"] == "wireguard"' && ok "connects, once the server answered" || no "up"
say "{\"do\":\"down\",\"uuid\":\"$U\"}"; wait_for 'not any(s["on"] for s in st["saved"] if s["uuid"] == "'"$U"'")' && ok "disconnects" || no "down"
say "{\"do\":\"import\",\"path\":\"$T/dead.conf\"}"; wait_for '"dead" in vpn' || no "import dead"; D=$(id_of dead)
say "{\"do\":\"up\",\"uuid\":\"$D\"}"; wait_for 'vpn["dead"]["busy"] and not vpn["dead"]["on"]' 20 && ok "is not called connected before that" || no "early"
wait_for 'not r[-1]["ok"] and r[-1]["why"] == "timeout"' 80 && wait_for 'not vpn["dead"]["on"] and not vpn["dead"]["busy"]' && ok "one that does not answer is switched off again" || no "dead"
say "{\"do\":\"import\",\"path\":\"$T/letter.conf\"}"; wait_for 'True' ; sleep .5; grep -q 'neither a WireGuard' "$T/said" && ok "other files are turned down" || no "letter"
if [ -z "$(find /usr/lib*/NetworkManager/VPN /usr/lib/*/NetworkManager/VPN /etc/NetworkManager/VPN -name '*openvpn*' 2>/dev/null)" ]; then say "{\"do\":\"import\",\"path\":\"$T/work.ovpn\"}"; wait_for 'v[-1].get("plugin") == "networkmanager-openvpn"' && ok "OpenVPN says what it needs" || no "plugin"
else say "{\"do\":\"import\",\"path\":\"$T/work.ovpn\"}"; sleep 1; ok "OpenVPN is here"; fi
# a real OpenVPN server on this computer, which wants a name and a password
if [ "$way" = here ] && command -v openvpn >/dev/null; then
    # not -addext: older OpenSSL then writes it twice, and turns its own certificate down
    printf '[req]\ndistinguished_name=d\nx509_extensions=v\nprompt=no\n[d]\nCN=server\n[v]\nbasicConstraints=critical,CA:TRUE\n' > "$T/ssl.cnf"
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 9 -config "$T/ssl.cnf" -keyout "$T/k.pem" -out "$T/c.pem" 2>/dev/null
    printf '#!/bin/sh\n[ "$(cat "$1" | tr "\\n" :)" = "rara:right:" ]\n' > "$T/check"; chmod 755 "$T" "$T/check"; chmod 644 "$T"/*.pem; g=$(getent group nobody >/dev/null && echo nobody || echo nogroup)
    sudo env "PATH=$PATH:/usr/sbin:/sbin" openvpn --dev tun9 --dev-type tun --port 11940 --proto udp4 --local 127.0.0.1 --server 10.8.0.0 255.255.255.0 --topology subnet --ca "$T/c.pem" --cert "$T/c.pem" --key "$T/k.pem" --dh none --verify-client-cert none --username-as-common-name --script-security 2 --auth-user-pass-verify "$T/check" via-file > "$T/server.log" 2>&1 &
    { printf 'client\ndev tun\nproto udp4\nremote 127.0.0.1 11940\nnobind\nauth-user-pass\nroute-nopull\n<ca>\n'; cat "$T/c.pem"; echo '</ca>'; } > "$T/work.ovpn"
    if [ -n "$(find /usr/lib*/NetworkManager/VPN /usr/lib/*/NetworkManager/VPN /etc/NetworkManager/VPN -name '*openvpn*' 2>/dev/null)" ]; then
        sleep 1; say "{\"do\":\"import\",\"path\":\"$T/work.ovpn\"}"; wait_for 'vpn["work"]["tunnel"]["ask"]' && ok "OpenVPN: knows that it needs a password" || no "OpenVPN: import"; V=$(id_of work)
        say "{\"do\":\"login\",\"uuid\":\"$V\",\"user\":\"rara\",\"password\":\"wrong\"}"; wait_for 'not r[-1]["ok"] and r[-1]["vpn"] == "openvpn" and r[-1]["why"] in ("login", "server")' 200 && ok "OpenVPN: says that a password is wrong" || no "OpenVPN: wrong password"
        say "{\"do\":\"login\",\"uuid\":\"$V\",\"user\":\"rara\",\"password\":\"right\"}"; wait_for 'r[-1]["ok"] and r[-1]["vpn"] == "openvpn"' 200 && ok "OpenVPN: connects" || { no "OpenVPN: connects"; tail -8 "$T/server.log"; sudo grep -hE "nm-openvpn" /var/log/messages /var/log/syslog /var/log/daemon.log 2>/dev/null | tail -12; sudo journalctl -q -n 25 --no-pager -o cat -u NetworkManager; nmcli device; nmcli connection show --active; sudo cat /etc/NetworkManager/conf.d/92-ararya-vpn.conf; }
        say "{\"do\":\"down\",\"uuid\":\"$V\"}"; sleep 1; nmcli connection delete work >/dev/null 2>&1
    fi
fi
[ "$way" != here ] || { nmcli -t -f UUID,NAME connection show | grep -E ':(My office|dead)' | cut -d: -f1 | xargs -r nmcli connection delete >/dev/null 2>&1; sudo nmcli connection delete srv >/dev/null 2>&1; sudo pkill -x openvpn; }
[ -s "$T/err" ] && { echo "FAIL it complained"; tail -5 "$T/err"; bad=1; }
exit $bad
