#!/usr/bin/env bash
# Moving a project to the Trash from Ararya Dev: what it says would be lost, and what it refuses. In a home folder of its own; the Trash is a stand-in.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$T"/{home,bin,run,trash}
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; cat "$T/out"; exit 1; }
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local/share XDG_STATE_HOME=$T/home/.local/state XDG_RUNTIME_DIR=$T/run T GIT_CONFIG_GLOBAL=$T/gitconfig
git config --global user.name T; git config --global user.email t@example.test; git config --global init.defaultBranch main
f() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
f gio '[ "$1" = trash ] && shift && mv -- "$@" "$T/trash/"'; f systemctl 'exit 0'; f ss 'cat "$T/ss" 2>/dev/null'; export PATH=$T/bin:$PATH
d() { python3 -I "$S/dev.py" "$@" > "$T/out" 2>&1; }; j() { python3 -Ic "import json,sys; d=json.load(open(sys.argv[1])); print($1)" "$T/out"; }
P=$HOME/code/app; git init -q "$P"; (cd "$P"; echo a > a; git add .; git commit -qm one; echo b > a; echo c > c)
d about "$P"; [ "$(j '(d["git"], d["changed"], d["only"], d["remote"], d["runs"])')" = "(True, 2, 1, False, [])" ] && ok "says what is not saved anywhere else" || no about
for x in "$HOME" "$HOME/code" / /etc "$HOME/code/../code/app" relative "$HOME/nothing"; do d trash "$x"; [ -n "$(j 'd.get("error") or ""')" ] || no "$x"; done; ln -s "$P" "$HOME/link"; d trash "$HOME/link"; [ -n "$(j 'd.get("error") or ""')" ] && [ -d "$P/.git" ] && ok "nothing but a real project" || no refuse
(cd "$P"; exec -a server sleep 30) & W=$!; sleep .2; echo "LISTEN 0 5 127.0.0.1:5173 0.0.0.0:* users:((\"node\",pid=$W,fd=3))" > "$T/ss"
d trash "$P"; [[ "$(j 'd["error"]')" == *"node on 5173"* ]] && [ -d "$P" ] && ok "not while something runs in it" || no runs; kill $W; rm "$T/ss"
d trash "$P"; [ "$(j d)" = "{'done': True}" ] && [ ! -e "$P" ] && [ "$(cat "$T/trash/app/a")" = b ] && ok "to the Trash, whole" || no trash
