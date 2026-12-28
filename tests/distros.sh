#!/usr/bin/env bash
# Other distributions than Arch: the translator of packages, and the installer. dnf, apt, xbps, nix and sudo are played by scripts here;
# nothing is downloaded and nothing on this computer changes. It shows that our side is right, not that their repositories have it all.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); [ -e "$here/install.sh" ] || here=/usr/share/ararya-shell
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; export T
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -30 "$T/out" 2>/dev/null; exit 1; }
# this computer without its own package tools
mkdir -p "$T"/{sys,bin}; ln -s /usr/bin/* "$T/sys/" 2>/dev/null || true
(cd "$T/sys"; rm -f pacman pacman-* checkupdates yay paru git matugen Hyprland hyprland start-hyprland qs quickshell kitty fd dnf rpm apt-get apt-cache apt-mark dpkg-query zypper nix nix-build nix-env sudo systemctl curl fc-list fc-cache pgrep hyprctl notify-send busctl gsettings pw-dump)
real=$HOME; export ARARYA_OS_RELEASE=$T/os ARARYA_LOCAL=$T/local ARARYA_ETC=$T/etc ARARYA_USR=$T/usr ARARYA_SDDM=$T/sddm XDG_RUNTIME_DIR=$T/run DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere USER=${USER:-t}
unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY; mkdir -p "$T/run"
f() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
f sudo 'echo "sudo $*" >> "$T/log"; while [[ ${1:-} = -* ]]; do [ "$1" != -v ] || exit 0; shift; done
case "$1 ${2:-}" in "usermod "*|"addgroup "*|"xbps-install "*|"ln -s /etc/sv"*) exit 0;; "tee "*|"mkdir "*|"cp "*|"install "*|"ln "*|"sed "*|"mv "*|"rm "*|"chmod "*) case "${@: -1}" in /etc/*|/usr/*|/run/*) exit 0;; esac;; */lib/ararya/boot*) exit 0;; esac; exec "$@"'
for c in systemctl fc-list fc-cache pgrep hyprctl notify-send busctl gsettings pw-dump timedatectl; do f $c 'exit 1'; done
# a download is an empty file, except for what is looked at
f curl 'o=""; while [ $# -gt 0 ]; do case $1 in -o) o=$2; shift;; http*) u=$1;; esac; shift; done; echo "$u" >> "$T/web"; [ -z "$o" ] || echo "[copr]" > "$o"; case $u in *qylock*|*matugen*|*Tela*|*adw-gtk3*) exit 22;; esac'
f g++ "exit 1"      # the Qt style is built in another test; here it would only take time
export PATH=$T/bin:$T/local/bin:$T/sys
start() { rm -rf "$T"/{home,local,etc,usr,sddm,log,web}; mkdir -p "$T"/{home,etc,usr}; export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local/share XDG_STATE_HOME=$T/home/.local/state XDG_CACHE_HOME=$T/home/.cache; : > "$T/log"; : > "$T/web"; : > "$T/pkgs"; printf '%s\n' "$1" > "$T/os"; hash -r; }
P() { python3 -I "$here/config/quickshell/scripts/compat/pacman" "$@"; }

echo "== the list of names"
awk -F' ' '!/^#/ && (NF < 3 || NF > 4) { print "line " NR ": " $0; bad = 1 } END { exit bad }' "$here/config/quickshell/scripts/compat/names.tsv" && ok "three columns everywhere, and a fourth where Nix can help" || no "names.tsv"
[ -z "$(grep -v '^#' "$here/config/quickshell/scripts/compat/names.tsv" | cut -d' ' -f1 | sort | uniq -d)" ] && ok "no name twice" || no "a name is there twice"

echo "== distributions made from others"
kin() { printf '%s\n' "$1" > "$T/os"; ARARYA_OS_RELEASE=$T/os python3 -I - "$here/config/quickshell/scripts/compat/pacman" <<'S'
import sys
g = {"__file__": sys.argv[1], "__name__": "x"}; exec(open(sys.argv[1]).read().split("try: sys.exit(main")[0], g); print(g["family"]().key)
S
}
is() { [ "$(kin "$2")" = "$1" ] || no "$2 is not $1"; }
is debian $'ID=linuxmint\nID_LIKE="ubuntu debian"'; is debian $'ID=pop\nID_LIKE="ubuntu debian"'; is debian $'ID=kali\nID_LIKE=debian'; is debian $'ID=zorin\nID_LIKE="ubuntu debian"'
is fedora $'ID="rocky"\nID_LIKE="rhel centos fedora"'; is fedora $'ID=nobara\nID_LIKE="rhel centos fedora"'; is suse $'ID="opensuse-tumbleweed"\nID_LIKE="opensuse suse"'
is gentoo $'ID=funtoo\nID_LIKE=gentoo'; is alpine $'ID=postmarketos\nID_LIKE="alpine"'; is nix $'ID=lfs'; is solus $'ID=solus'; is slackware $'ID=salix\nID_LIKE="slackware"'; is guix $'ID=guix'; ok "go the way of the one they come from"

echo "== Fedora"
start $'ID=fedora\nVERSION_ID=45\nNAME="Fedora Linux"'
f rpm 'case "$*" in *-qa*) sed "s/ /\t/" "$T/pkgs";; *-qf*) for x in "$@"; do case $x in /*) [ $x = /a ] && echo "firefox 140" || echo "file $x is not owned by any package";; esac; done;; "-e --test"*) echo "	libfoo is needed by (installed) bar-tool-1.2-3.fc45.x86_64" >&2;; esac'
f dnf 'case "$*" in *repoquery*--userinstalled*) echo firefox;; *repoquery*--upgrades*) printf "firefox\t141-1\tupdates\t9000\t1\tu\tl\ta browser\n";; *repoquery*) for n in "$@"; do case $n in hyprland) v=0.57.2-5;; quickshell|matugen|kitty|fd-find|firefox|sddm|python3|gcc-c++) v=1-1;; *) continue;; esac; printf "$n\t$v\tcopr\t1000\t2000\thttps://x\tGPL\tabout $n\n"; done;;
install*) shift; for x in "$@"; do [[ $x = -* ]] || echo "$x 1-1" >> "$T/pkgs"; case $x in hyprland|quickshell|kitty) printf "#!/bin/sh\n" > "$T/local/bin/$x"; chmod +x "$T/local/bin/$x";; esac; done;; esac'
echo "fd-find 10-1" > "$T/pkgs"
[ "$(P -T fd gcc tela-circle-icon-theme-standard | xargs)" = gcc ] && ok "names are translated, and what is not needed is not missed" || no "-T"
[ "$(P -Q fd)" = "fd 10-1" ] && ok "an installed package answers to its name on Arch" || no "-Q"
[ "$(P -Qo /a /b 2>/dev/null || true)" = "/a is owned by firefox 140" ] && ok "whose file it is" || no "-Qo"
[ "$(P -T --offered gcc lazygit | xargs)" = gcc ] && ok "what the distribution does not have is not asked for" || no "--offered"
P -Rs --print firefox > "$T/out" 2>&1 && no "removed" || { echo "firefox 1-1" >> "$T/pkgs"; P -Rs --print firefox > "$T/out" 2>&1 && no "said nothing" || grep -q "required by bar-tool" "$T/out" && ok "what others need stays" || no "-Rs"; }
cp "$here/config/quickshell/scripts/compat/pacman" "$T/checkupdates"; cp "$here/config/quickshell/scripts/compat/names.tsv" "$T/"
[ "$(python3 -I "$T/checkupdates")" = "firefox 1-1 -> 141-1" ] && ok "updates" || no "checkupdates"
: > "$T/pkgs"; bash "$here/install.sh" --yes --theme nord < /dev/null > "$T/out" 2>&1 || no "the installer"
grep -q "fedora-45" "$T/web" && [ -s "$T/etc/yum.repos.d/ararya-hyprland.repo" ] && grep -q "^hyprland " "$T/pkgs" && ok "Hyprland comes from the COPR" || no "copr"
[ -L "$T/local/bin/pacman" ] && [ -x "$T/local/bin/qs" ] && [ -e "$HOME/.config/quickshell/shell.qml" ] && grep -q '"nord"' "$HOME/.config/quickshell/settings.json" && ok "the shell is in place" || no "files"
bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 || no "a second time"
[ "$(grep -c "^hyprland " "$T/pkgs")" = 1 ] && ok "a second time installs nothing twice" || no "twice"

echo "== Debian"
start $'ID=debian\nNAME="Debian GNU/Linux"'
f dpkg-query 'case "$*" in *Status*) while read -r n v; do printf "installed\t$n\t$v\n"; done < "$T/pkgs";; *-S*) echo "firefox-esr: /usr/share/applications/firefox-esr.desktop"; echo "libc6:amd64, libc6:i386: /y";; esac'
f apt-cache 'case $1 in show) for x in "$@"; do case $x in hyprland) v=0.57.2-1;; quickshell|kitty|g++|fd-find|hyprland-guiutils|sddm) v=1:2-1;; *) continue;; esac; printf "Package: $x\nVersion: $v\nInstalled-Size: 10\nSize: 2000\nDescription: about $x\n\n"; done;; search) echo "gimp - Pictures";; esac'
f apt-mark 'echo kitty'; f apt-get 'case "$*" in "-s full-upgrade"*) echo "Inst kitty [1] (2 Debian:14 [amd64])";; "-s remove"*) echo "Remv kitty [1]"; echo "Remv kitty-doc [1]";; -s*) echo "Inst g++ (1 Debian [amd64])";; install*) for x in "$@"; do case $x in install|-*) ;; *) echo "$x 1" >> "$T/pkgs"; case $x in hyprland|quickshell|kitty) printf "#!/bin/sh\n" > "$T/local/bin/$x"; chmod +x "$T/local/bin/$x";; esac;; esac; done;; esac'
rm "$T"/bin/{dnf,rpm}; hash -r
[ "$(P -T gcc || true)" = gcc ] && ok "asks dpkg" || no "-T"
[ "$(P -Qo /usr/share/applications/firefox-esr.desktop)" = "/usr/share/applications/firefox-esr.desktop is owned by firefox-esr ?" ] && ok "whose file it is" || no "-Qo"
echo "kitty 1" > "$T/pkgs"; P -Rs --print kitty > "$T/out" 2>&1 && no "took another along" || { grep -q "required by kitty-doc" "$T/out" && ok "what others need stays" || no "-Rs"; }
: > "$T/pkgs"; bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 || no "the installer"
grep -q "^hyprland " "$T/pkgs" && grep -q "^g++ " "$T/pkgs" && ! grep -q "^gcc " "$T/pkgs" && [ -e "$HOME/.config/quickshell/shell.qml" ] && ok "installs with apt, under the names of Debian" || no "apt"

echo "== a distribution without Hyprland"
start $'ID=void\nNAME="Void"'; rm "$T"/bin/{apt-*,dpkg-query}
f xbps-query 'case $1 in -l) sed "s/^\(\S*\) \(\S*\)/ii \1-\2 about/" "$T/pkgs";; -Rs) printf "[-] kitty-0.40_1   A terminal\n[*] gimp-3.0_2   Pictures\n";; -o) echo "gimp-3.0_2: /a (regular file)";; esac'; f xbps-install 'exit 0'
echo "gimp 3.0_2" > "$T/pkgs"; hash -r
[ "$(P -Q gimp)" = "gimp 3.0_2" ] && [ "$(P -Qoq /a)" = gimp ] && P -Ss Pictures | grep -q "void/gimp 3.0_2" && ok "xbps is understood" || no "xbps"
f nix-build 'echo "nix-build $*" >> "$T/log"; while [ $# -gt 0 ]; do case $1 in -A) a=$2;; -o) o=$2;; esac; shift; done; mkdir -p "$o/bin" "$o/share/ararya" "$o/share/fonts"; echo ":" > "$o/share/ararya/env"; echo "hyprland quickshell kitty matugen" > "$o/share/ararya/packages"; for x in Hyprland qs kitty matugen; do printf "#!/bin/sh\n" > "$o/bin/$x"; chmod +x "$o/bin/$x"; done'
bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 || no "the installer"
grep -q "nix-build.*-A desktop" "$T/log" && [ -x "$T/local/bin/ararya-session" ] && grep -q "ararya-session" "$T/usr/share/wayland-sessions/ararya.desktop" && [ -e "$HOME/.config/quickshell/shell.qml" ] && ok "the programs come from Nix, with a session of their own" || no "nix"
[ ! -e "$HOME/.local/share/ararya/apps" ] && [ -f "$HOME/.local/share/ararya/programs" ] && ok "the place of Ararya Store stays free" || no "the place of the apps"
printf 'PATH=/usr/sbin:/usr/bin\n. "%s/config/kitty/shell.sh"\necho "at $PATH"\n' "$here" > "$T/rc"
TERM=dumb bash --noprofile --rcfile "$T/rc" -i -c 'true' < /dev/null 2>/dev/null | grep -q '^at /usr/sbin:/usr/bin:.*/ararya/desktop/bin' && ok "a terminal that sets PATH anew still finds them" || no "PATH in a terminal"
sh -n "$T/local/bin/ararya-session" && sh -n "$T/local/lib/ararya/boot" && ok "what starts it can be read" || no "syntax"
: > "$T/log"; ARARYA_UPDATE=1 bash "$here/install.sh" < /dev/null > "$T/out" 2>&1 || no "an update"; ! grep -q nix-build "$T/log" && ok "an update of the shell does not fetch them again" || no "fetched again"

cp "$T/bin/nix-build" "$T/nb"; f nix-build 'echo x >> "$T/tries"; [ "$(wc -l < "$T/tries")" -ge 3 ] || exit 1; exec bash "$T/nb" "$@"'
rm -f "$T/tries"; ARARYA_WAIT=0 bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && grep -q "try 3 of 4" "$T/out" && ok "a broken connection does not end the installation" || no "a broken connection"
f nix-build 'echo x >> "$T/tries"; exit 1'; f df 'printf "a b c d e f\n/dev/x 9 9 90000 99%% /\n"'; rm -f "$T/tries"
ARARYA_WAIT=0 bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && no "went on with a full disk"; grep -q "The disk is full: 87 MB" "$T/out" && [ "$(wc -l < "$T/tries")" = 1 ] && ok "a full disk is called by its name, and not tried again" || no "a full disk"
rm "$T/bin/df"; mv "$T/nb" "$T/bin/nix-build"; hash -r

echo "== Linux From Scratch"
start $'ID=lfs\nNAME="Linux From Scratch"'; rm "$T"/bin/xbps-*; hash -r
ARARYA_ROOTDIR=$T/empty bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && no "went on without a foundation" || { grep -q "Install these, then run this again" "$T/out" && grep -q "Linux-PAM" "$T/out" && grep -q "/dev/shm" "$T/out" && [ ! -e "$HOME/.config/quickshell" ] && ok "says by name what is missing, and changes nothing in your home folder" || no "foundation"; }
bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && [ -e "$HOME/.config/quickshell/shell.qml" ] && [ -x "$T/local/bin/ararya-session" ] && ok "with the foundation it goes on, without any package tool" || no "lfs"

echo "== Guix System"
start $'ID=guix\nNAME="Guix System"'; mv "$T/bin/nix-build" "$T/nb"; hash -r
if [ ! -d /nix ]; then bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && no "went on" || { grep -q "nix-service-type" "$T/out" && ok "says what to put in config.scm" || no "guix"; }; fi
mv "$T/nb" "$T/bin/nix-build"; hash -r; bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && [ -x "$T/local/bin/ararya-session" ] && ok "goes on when Nix is there" || no "guix with Nix"

echo "== NixOS"
start $'ID=nixos\nNAME=NixOS'; mkdir -p "$T/etc/nixos"; printf '{ ... }:\n{\n  imports =\n    [ # hardware\n      ./hardware-configuration.nix\n    ];\n}\n' > "$T/etc/nixos/configuration.nix"; cp "$T/etc/nixos/configuration.nix" "$T/before"
for x in Hyprland qs kitty matugen; do f $x 'exit 0'; done
f nixos-rebuild 'exit 1'; bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && no "went on after an error" || { cmp -s "$T/before" "$T/etc/nixos/configuration.nix" && ok "when it can not be built the configuration is as before" || no "configuration"; }
f nixos-rebuild 'echo "rebuild $*" >> "$T/log"'; bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 || no "the installer"
grep -q "rebuild switch" "$T/log" && [ "$(grep -c '\./ararya' "$T/etc/nixos/configuration.nix")" = 1 ] && [ -e "$T/etc/nixos/ararya/default.nix" ] && [ -x "$T/etc/nixos/ararya/compat/pacman" ] && [ -e "$HOME/.config/quickshell/shell.qml" ] && ok "a module in the configuration, and the shell in place" || no "module"
bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && [ "$(grep -c '\./ararya' "$T/etc/nixos/configuration.nix")" = 1 ] && ok "a second time it is not added twice" || no "twice"

echo "== a system that is read only"
start $'ID=fedora\nVERSION_ID=45\nNAME="Fedora Silverblue"'; mkdir -p "$T/empty/run"; touch "$T/empty/run/ostree-booted"
ARARYA_ROOTDIR=$T/empty bash "$here/install.sh" --yes < /dev/null > "$T/out" 2>&1 && no "tried it" || { grep -q "read only" "$T/out" && ! grep -q "sudo [^-]" "$T/log" && ok "says so and changes nothing" || no "read only"; }
