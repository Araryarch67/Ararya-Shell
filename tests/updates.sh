#!/usr/bin/env bash
# Ararya Updates: Arch, AUR, Flatpak, Git and firmware, with stand-ins for all of them. Nothing on this computer changes.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$T"/{home,bin}
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -20 "$T/out" 2>/dev/null; exit 1; }
export S HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local/share T ARARYA_NEWS=file://$T/none ARARYA_RELEASES=file://$T/none ARARYA_AUR=file://$T/none
export GIT_CONFIG_GLOBAL=$T/gitconfig; git config --global user.name T; git config --global user.email t@example.test; git config --global init.defaultBranch main; git config --global protocol.file.allow always
f() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
f checkupdates 'echo "linux 6.1-1 -> 6.2-1"'; f sudo 'echo "sudo $*" >> "$T/did"; [ ! -e "$T/broken" ]'
f pacman 'case $1 in -Qm) echo "tool-bin 1-1"; echo "thing-git r1-1";; -Sup) echo "linux 5000000 core";; esac'
f yay 'echo "yay $*" >> "$T/did"; [ "$1" != -Qua ] || { echo "tool-bin 1-1 -> 2-1"; echo "thing-git r1-1 -> latest-commit"; echo "old 1 -> 2 [ignored]"; }'
f flatpak 'echo "flatpak $*" >> "$T/did"; case $1 in list) printf "org.a.App\t1.0\n";; remote-ls) printf "An App\torg.a.App\t1.1\t12.5 MB\nRuntime\torg.a.Platform\t\t1,2 GB\n";; esac'
f fwupdmgr '[ "$1" != get-updates ] || echo "{\"Devices\":[{\"Name\":\"SSD\",\"Version\":\"1\",\"Releases\":[{\"Version\":\"2\",\"Size\":100}]}]}"'
export PATH=$T/bin:$PATH
u() { python3 -I "$S/updates.py" "$@" > "$T/out" 2>&1; }; j() { python3 -Ic "import json,sys; d=json.load(open(sys.argv[1])); print($1)" "$T/out"; }
git init -q "$T/odd"; git -C "$T/odd" config core.fsmonitor "touch $T/evil"
u add "$T/odd" && no "a folder that runs programs" || { grep -q "make Git run programs" "$T/out" && [ ! -e "$T/evil" ] && ok "a folder whose own settings start programs is refused" || no evil; }
f pgrep 'echo "12 pacman"'; : > "$T/did"; u repair unlock && no "took the lock of a running pacman" || { [ ! -s "$T/did" ] && ok "a lock in use is left alone" || no lock; }
f pgrep 'exit 1'; u repair unlock && grep -q "sudo rm -f -- /var/lib/pacman/db.lck" "$T/did" && ok "an old one is taken away" || no unlock
u; j 'd["free"]' > /dev/null; case $(python3 -Ic 'import os,sys; sys.argv=["x"]; exec(open(os.environ["S"] + "/updates.py").read().split("class Stop")[0]); print(os.environ["CHECKUPDATES_DB"])' 2>/dev/null || echo "$HOME") in "$HOME"*) ok "the list of packages is kept in your own folder";; *) no place;; esac
git init -q "$T/up"; (cd "$T/up"; echo 'all:' > Makefile; git add .; git commit -qm one); git clone -q "$T/up" "$T/home/prog"
u add "$T/home/prog" && [ "$(j 'd["guess"]')" = 'make && make install PREFIX=$HOME/.local' ] && ok "a folder with a Git project, with a proposal how to build it" || no add
u add "$T/home" && no "a folder without Git" || ok "a folder without Git is refused"
u add "ext::sh -c touch% $T/evil" x && no "ext" || { [ ! -e "$T/evil" ] && ok "an address cannot run a program" || no evil; }
u; [ "$(j 'sorted((x["from"], x["name"], x["new"]) for x in d["updates"])')" = "[('arch', 'linux', '6.2-1'), ('aur', 'thing-git', 'new commits'), ('aur', 'tool-bin', '2-1'), ('firmware', 'SSD', '2'), ('flatpak', 'An App', '1.1'), ('flatpak', 'Runtime', 'new build')]" ] && [ "$(j 'd["download"]')" = 1217500100 ] && ok "Arch, AUR, Flatpak and firmware in one list" || no list
(cd "$T/up"; echo x > new; git add .; git commit -qm "Faster start"); u; [ "$(j '[x["note"] for x in d["updates"] if x["from"]=="git"]')" = "['1 new commit: Faster start']" ] && ok "a program from Git has new commits" || no git
u install git:prog && no "built without a command" || { grep -q "no build command" "$T/out" && ok "nothing is built before you wrote how" || no nobuild; }
u build prog 'cat new > "$HOME/installed"'; [ ! -e "$HOME/installed" ] || no "build ran too early"; u install git:prog && [ "$(cat "$HOME/installed")" = x ] && u && [ "$(j '[x for x in d["updates"] if x["from"]=="git"]')" = "[]" ] && ok "pulls, builds and is up to date" || no build
echo mine >> "$HOME/prog/Makefile"; (cd "$T/up"; echo y > new; git commit -qam two); u install git:prog && no dirty || { grep -q "You changed files" "$T/out" && grep -q mine "$HOME/prog/Makefile" && ok "your own changes are left alone" || no dirty; }
: > "$T/did"; u install arch aur flatpak && [ "$(cat "$T/did")" = "sudo pacman -Syu
yay -Sua --devel
flatpak update" ] && ok "all in order: Arch first, then the AUR" || no order
touch "$T/broken"; : > "$T/did"; u install arch aur && no half || { ! grep -q yay "$T/did" && ok "no AUR on top of a broken upgrade" || no half; }
rm "$T/bin/yay"; if ! PATH=$T/bin:/usr/bin command -v yay paru > /dev/null; then echo '{"results":[]}' > "$T/none"; else echo "skip without a helper: yay is installed here"; fi
mkdir -p "$XDG_DATA_HOME/ararya/apps/openklip" "$T/gh/OpenKlip/releases"; echo old > "$XDG_DATA_HOME/ararya/apps/openklip/OpenKlip"; export ARARYA_GITHUB=file://$T/gh XDG_CACHE_HOME=$T/cache
printf '{"tag_name":"v2.0.0","assets":[{"name":"OpenKlip-x86_64.AppImage","size":7,"digest":"sha256:%064d","browser_download_url":"https://x.test/f"}]}' 1 > "$T/gh/OpenKlip/releases/latest"
u; [ "$(j '[(x["name"], x["old"], x["new"], x["id"]) for x in d["updates"] if x["from"]=="own"]')" = "[('OpenKlip', 'older', '2.0.0', 'openklip')]" ] && ok "an app from GitHub has a new version" || no own
rm "$T/gh/OpenKlip/releases/latest"; u; [ "$(j 'd["trouble"].get("own")')" = "GitHub did not answer about OpenKlip" ] && ok "and it says when GitHub does not answer" || no silent
u forget prog; [ -d "$HOME/prog" ] && u sources && [ "$(j d)" = "[]" ] && ok "off the list, the folder stays" || no forget
