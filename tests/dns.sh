#!/usr/bin/env bash
# DNS for the whole computer: what is written, and that a server that finds nothing leaves everything as before
set -uo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; bad=0; A=$T/at
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; cat "$T/out"; bad=1; }
mkdir -p "$A"/{etc/NetworkManager,usr/lib/systemd,run/systemd/system} "$T/bin"; touch "$A/usr/lib/systemd/systemd-resolved"; echo 'nameserver 192.168.1.1' > "$A/etc/resolv.conf"
printf '#!/bin/sh\necho "$*" >> %s/did\n[ "$1" = is-enabled ] && echo disabled\nexit 0\n' "$T" > "$T/bin/systemctl"; chmod +x "$T/bin/systemctl"
d() { PATH=$T/bin:$PATH ARARYA_AT=$A python3 -I "$S/dns.py" "$@" > "$T/out" 2>&1; }
CF='{"id":"cloudflare","name":"Cloudflare","servers":["1.1.1.1","1.0.0.1"],"tls":"cloudflare-dns.com"}'
d write "$CF" && grep -q '^DNS=1.1.1.1#cloudflare-dns.com 1.0.0.1#' "$A/etc/systemd/resolved.conf.d/90-ararya.conf" && grep -q '^DNSOverTLS=yes' "$A/etc/systemd/resolved.conf.d/90-ararya.conf" && [ "$(readlink "$A/etc/resolv.conf")" = /run/systemd/resolve/stub-resolv.conf ] && ok "encrypted, for the whole computer" || no "use"
d state && grep -q '"now": "cloudflare", "safe": true' "$T/out" && ok "says what is in use" || no "state"
d write "${CF//cloudflare/quad9}" ; d write "${CF/cloudflare-dns.com/dns.quad9.net}" && d write null && [ ! -L "$A/etc/resolv.conf" ] && grep -q 192.168.1.1 "$A/etc/resolv.conf" && [ -z "$(find "$A/etc" -name '*ararya*')" ] && grep -q 'disable --now systemd-resolved' "$T/did" && ok "automatic: all as it was" || no "automatic"
ARARYA_FINDS=0 d write "$CF" && no "accepted a dead one" || { [ ! -L "$A/etc/resolv.conf" ] && grep -q 192.168.1.1 "$A/etc/resolv.conf" && [ -z "$(find "$A/etc" -name '*ararya*')" ] && grep -q 'everything is as before' "$T/out" && ok "one that finds nothing is taken back" || no "back"; }
d write '{"id":"own","name":"x","servers":["1.1.1.1\nx"],"tls":""}' && no "newline" || ok "only addresses get in"
d write '{"id":"own","name":"x","servers":["1.1.1.1"],"tls":"evil.example"}' && no "tls" || ok "only names that are known get in"
rm "$A/usr/lib/systemd/systemd-resolved"; d write '{"id":"own","name":"Own","servers":["192.168.1.5"],"tls":""}' && grep -q '^servers=192.168.1.5$' "$A/etc/NetworkManager/conf.d/91-ararya-dns.conf" && ok "a server of your own, through NetworkManager" || no "own"
d write "$CF" && no "no resolved" || ok "says what encryption needs"
exit $bad
