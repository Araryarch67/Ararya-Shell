#!/usr/bin/env bash
# Installs Ararya Shell for the user who runs it: on Arch Linux, and through tools/distro.sh on other distributions.
#   ./install.sh                 opens a window that asks what you want. On a console it can open one too
#   ./install.sh --text          asks in the terminal instead
#   ./install.sh --yes           asks nothing: packages, files, colors, and what a new computer lacks
# It also works without a copy of this repository: it fetches the newest release itself.
#   bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/main/install.sh)
# ./install.sh --help lists the rest.
# Files it replaces are moved to ~/.local/share/ararya/backup-<time> first. It remembers what it installed: the next time,
# a config file that you changed stays yours, and a new version of it is put next to it as <name>.new.
set -euo pipefail
usage() { cat <<'U'
Installs Ararya Shell for the user who runs it. Made on Arch Linux; other distributions get what they need in their own way.

  ./install.sh                 opens a window that asks what you want
  ./install.sh --text          asks in the terminal instead
  ./install.sh --yes           asks nothing: takes the defaults and turns on what a new computer lacks

What you want, for the terminal. With one of these it opens no window:
  --theme NAME                 the colors. "--theme list" shows the names
  --no-apps                    without Firefox and VLC
  --emulator                   with QEMU for Ararya Emulator, about 150 MB
  --plain-firefox              Firefox keeps its own look
  --nvim, --no-nvim            our Neovim setup instead of yours, or not at all
  --ready                      turns on what the check-up would miss, such as Bluetooth and network time
  --no-packages                only files and colors

Files it replaces are kept in ~/.local/share/ararya/backup-<time>.
U
}
asroot() { cat <<'U'
Run this as your normal user, not as root. No user yet? As root, with your own name for NAME:

  pacman -S --needed sudo
  useradd -m -G wheel NAME && passwd NAME
  echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel

Then log out with "exit", log in as NAME, and run this again.
U
}
self=${BASH_SOURCE[0]:-}; here=""
[ ! -f "$self" ] || here=$(cd "$(dirname "$self")" && pwd)
# only this file, such as from curl: get the rest, and go on from there
if [ -z "$here" ] || [ ! -e "$here/config/quickshell/shell.qml" ]; then
    case " $* " in *" --help "*|*" -h "*) usage; exit 0;; esac
    [ "$EUID" -ne 0 ] || { asroot; exit 1; }
    command -v sudo >/dev/null || { echo "This needs sudo. As root, install it with the package tool of your distribution and allow your user to use it."; exit 1; }
    for c in curl tar gzip; do command -v $c >/dev/null || { echo "This needs $c. Install it with the package tool of your distribution."; exit 1; }; done
    repo=${ARARYA_REPO:-https://github.com/Araryarch67/Ararya-Shell}
    if command -v git >/dev/null; then ref=${ARARYA_REF:-$(git ls-remote --tags --refs --sort=-v:refname "$repo" 'v*' | sed -n '1s#.*refs/tags/##p')}
    else ref=${ARARYA_REF:-$(curl -fsSIL -o /dev/null -w '%{url_effective}' "$repo/releases/latest" | sed -n 's#.*/tag/##p')}; fi
    [ -n "$ref" ] || { echo "$repo did not answer. Is the internet working? Nothing was changed."; exit 1; }
    work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
    echo ":: Getting Ararya Shell ${ref#v}"
    if command -v git >/dev/null; then git -c advice.detachedHead=false clone -q --depth 1 --branch "$ref" "$repo" "$work/Ararya-Shell"
    else mkdir "$work/Ararya-Shell"; curl -fsSL "$repo/archive/$ref.tar.gz" | tar -xz --strip-components=1 -C "$work/Ararya-Shell"; fi || { echo "It could not be downloaded. Is the internet working? Nothing was changed."; exit 1; }
    # after "curl | bash" the keyboard is still there, only not on this end
    code=0
    if [ ! -t 0 ] && [ -t 1 ] && { : < /dev/tty; } 2>/dev/null; then bash "$work/Ararya-Shell/install.sh" "$@" < /dev/tty || code=$?
    elif [ -t 0 ]; then bash "$work/Ararya-Shell/install.sh" "$@" || code=$?
    else bash "$work/Ararya-Shell/install.sh" "$@" < /dev/null || code=$?; fi
    exit $code
fi
conf=${XDG_CONFIG_HOME:-$HOME/.config} data=${XDG_DATA_HOME:-$HOME/.local/share}
backup="$data/ararya/backup-$(date +%Y%m%d-%H%M%S)"
say() { printf '\033[1;36m::\033[0m %s\n' "$*"; }

packages=(
    hyprland hyprlock hypridle hyprpolkitagent quickshell matugen xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    qt6-multimedia qt6-multimedia-ffmpeg qt6-5compat qt6-svg qt6-wayland qt5-wayland qt5ct qt6ct breeze
    kitty starship neovim ripgrep lazygit nodejs npm tree-sitter-cli jq unzip 7zip dolphin ark ffmpegthumbs kio-extras fastfetch btop htop vim
    pipewire wireplumber pipewire-pulse pavucontrol networkmanager network-manager-applet bluez blueman upower power-profiles-daemon brightnessctl
    fd poppler grim slurp wl-clipboard wf-recorder hyprsunset tesseract tesseract-data-eng pacman-contrib pciutils libnotify xdg-utils udisks2 python-gobject alsa-utils libsecret restic kdeconnect sshfs dosfstools efibootmgr python gcc pkgconf qt6-base
    xdg-user-dirs qt6-imageformats rtkit wireless-regdb adwaita-cursors xorg-xrandr mesa-utils
    adw-gtk-theme tela-circle-icon-theme-standard ttf-material-symbols-variable ttf-iosevka-nerd ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
)
# without this pacman asks which of two it should take
if command -v pacman >/dev/null && [ -n "$(pacman -T jack)" ]; then packages+=(pipewire-jack); fi
videos=(firefox vlc)      # the browser on Super+B, and the player
# for Ararya Emulator; about 150 MB, so it is a choice
machines=(qemu-system-x86 qemu-ui-gtk qemu-ui-opengl qemu-audio-pipewire qemu-hw-display-virtio-vga qemu-hw-display-virtio-vga-gl qemu-hw-display-virtio-gpu qemu-hw-display-virtio-gpu-gl qemu-hw-usb-host edk2-ovmf swtpm)

[ "$EUID" -ne 0 ] || { asroot; exit 1; }
path0=$PATH      # before this adds to it
window="" getpkg=1 ready="" emulator="" apps=1 fox=1 vim=auto pickcolor="" walls=() room="" yes="" plain=""
if [ $# -eq 0 ] && [ -t 0 ] && [ -t 1 ] && [ -z "${ARARYA_UPDATE:-}" ]; then window=auto; fi
names() { sed -n 's/.*"id": *"\([^"]*\)".*/\1/p' "$here/config/quickshell/config/palettes.json"; }      # an empty Arch has no Python yet
palette() { python3 -Ic 'import json,sys; print(json.load(open(sys.argv[1])).get("palette", "everblush"))' "$conf/quickshell/settings.json" 2>/dev/null || echo everblush; }
while [ $# -gt 0 ]; do
    arg=$1; shift
    case $arg in
        --yes|-y) yes=1 ready=yes window="";; --help|-h) usage; exit 0;;
        --theme|--theme=*)
            if [ "$arg" = --theme ]; then pickcolor=${1:-list}; [ $# -eq 0 ] || shift; else pickcolor=${arg#*=}; fi
            if [ "$pickcolor" = list ]; then names; exit 0; fi
            names | grep -qxF -- "$pickcolor" || { echo "There is no theme \"$pickcolor\". These are there:"; names | sed 's/^/   /'; exit 2; };;
        --no-apps) apps="";; --plain-firefox) plain=1;; --nvim) vim=yes;; --no-nvim) vim=no;;
        --window) window=yes;; --text) window="";; --no-packages) getpkg="";; --emulator) emulator=1;; --ready) ready=yes;;
        *) echo "Unknown: $arg"; echo; usage; exit 2;;
    esac
done
# the password once is enough, however long the download takes
stay() {
    [ -z "${awake:-}" ] || return 0
    sudo -n true 2>/dev/null || sudo -v || { echo "This needs sudo, and your user has to be allowed to use it."; exit 1; }
    while sudo -n true && kill -0 $$; do sleep 50; done < /dev/null > /dev/null 2>&1 & awake=$!
}

. "$here/tools/distro.sh"
way=arch offered=""
if [ -n "$getpkg" ]; then distro; fi
case $way in
    native) window="" offered=--offered;;
    nixos) window="" getpkg="" ready=no;;
    nix) window="" getpkg=""; [ -n "${ARARYA_UPDATE:-}" ] || export ARARYA_SETUP=1;;
esac
if [ "$window" = auto ] && [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
    read -rp "Open the installer in a window? It needs the small program cage for that. [Y/n] " answer
    case $answer in [nN]*) window="";; esac
fi

# TLP and power-profiles-daemon can not be there together; yours stays
if command -v pacman >/dev/null && pacman -Qq tlp >/dev/null 2>&1; then for i in "${!packages[@]}"; do [ "${packages[i]}" != power-profiles-daemon ] || unset "packages[i]"; done; fi
greeter() { systemctl is-enabled -q display-manager 2>/dev/null; }
# how to get in from here
next() {
    if systemctl is-active -q display-manager 2>/dev/null; then echo "Log out and choose Hyprland."
    elif greeter; then echo "Restart the computer, and log in to Hyprland."
    elif [ "$way" = nix ]; then echo "Choose Ararya Shell on the login screen. Without one, log in on the console and start it with: $(case ":$path0:" in *:/usr/local/bin:*) ;; *) echo /usr/local/bin/;; esac)ararya-session"
    else echo "Log in on the console and start it with: start-hyprland"; fi
}
care() { python3 -I "$here/config/quickshell/scripts/checkup.py" "$@"; }

# pacman, after the window or the person at the terminal agreed
get() {
    local missing; mapfile -t missing < <(pacman -T $offered "$@")
    [ ${#missing[@]} -gt 0 ] || return 0
    stay
    if [ -n "$room" ]; then sudo pacman -S --needed --noconfirm --noprogressbar "${missing[@]}"
    else
        [ -n "$yes" ] && say "Installing ${#missing[@]} packages" || say "Installing what is missing. You see the list and are asked first."
        # a list of packages that is too old names files that are gone. Arch wants the whole system new then, not a part of it
        if ! sudo pacman -S --needed ${yes:+--noconfirm} "${missing[@]}"; then
            if [ -z "$yes" ]; then
                local again=n; [ ! -t 0 ] || read -rp "That did not work. Try once more, and bring the whole system up to date with it? [Y/n] " again
                case $again in [nN]*) echo "Nothing else was changed."; exit 1;; esac
            else say "That did not work. Once more, with the system up to date"; fi
            sudo pacman -Syu --needed ${yes:+--noconfirm} "${missing[@]}" || { echo "The packages could not be installed. Read the lines above. Nothing else was changed."; exit 1; }
        fi
    fi
    # a portal from before rtkit tells apps that they may not play sound with priority, and the kernel then stops them
    case " ${missing[*]} " in *" rtkit "*) systemctl --user try-restart xdg-desktop-portal 2>/dev/null || true;; esac
}
size() { local missing; mapfile -t missing < <(pacman -T "$@"); [ ${#missing[@]} -gt 0 ] || { echo 0; return; }; pacman -Sp --print-format %s "${missing[@]}" 2>/dev/null | awk '{n+=$1} END {print n+0}'; }

if [ -n "$window" ]; then
    show=()
    if [ -n "$getpkg" ]; then
        need=(quickshell ttf-material-symbols-variable noto-fonts qt6-wayland qt6-svg python)
        [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || need+=(cage)
        [ -z "$(pacman -T "${need[@]}")" ] || say "The window itself needs a few packages first."
        get "${need[@]}"
    fi
    [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || show=(cage --)
    command -v quickshell >/dev/null || { echo "The window needs quickshell. Use ./install.sh --text"; exit 1; }
    room=$(mktemp -d); cp -r "$here/config/quickshell" "$room/shell"; cp "$here/config/matugen/templates/quickshell.json" "$room/colors.template"
    python3 -I "$room/shell/scripts/palette.py" one everblush "$room/colors.template" "$room/shell/colors.json"
    printf '{ "palette": "everblush" }\n' > "$room/shell/settings.json"; : > "$room/progress"
    own=""; if [ -e "$conf/nvim/init.lua" ] && ! grep -qF " $conf/nvim/init.lua" "${XDG_STATE_HOME:-$HOME/.local/state}/ararya/installed" 2>/dev/null; then own=own; fi
    count=0 down=0 extra=0 soon=null
    if [ -n "$getpkg" ]; then
        say "Looking up what is needed"
        mapfile -t lacks < <(care needs); packages+=("${lacks[@]}")
        soon=$(care care | python3 -Ic 'import json,sys; print(json.dumps(sys.stdin.read().split("\n")[:-1]))')
        count=$(pacman -T "${packages[@]}" "${videos[@]}" | wc -l || true); down=$(size "${packages[@]}" "${videos[@]}"); extra=$(size "${machines[@]}")
    fi
    [ -e "$conf/quickshell/modules/drawers/Drawers.qml" ] && again=true || again=false
    [ -d "$conf/hypr" ] && hypr=true || hypr=false
    printf '{"missing":%s,"down":%s,"emulator":%s,"nvim":"%s","again":%s,"hypr":%s,"free":%s,"care":%s}\n' "$count" "$down" "$extra" "$own" "$again" "$hypr" "$(df -B1 --output=avail "$HOME" | tail -1)" "$soon" > "$room/info.json"
    if [ $((count + extra)) -gt 0 ] || [[ $soon == *'"'* ]]; then
        say "The installer needs your password once, here. The window opens after that."
        stay
    fi
    ARARYA_INSTALLER=$room QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-wayland;xcb}" "${show[@]}" quickshell -p "$room/shell/installer.qml" > "$room/window.log" 2>&1 & shown=$!
    ended() {
        local code=$?
        trap - EXIT
        exec 1>&3 2>&4
        if [ $code -eq 0 ]; then echo "@done" >> "$room/progress"; say "Done. $(next)"
        else echo "@fail It stopped before it was done" >> "$room/progress"; cp "$room/progress" "$HOME/ararya-install.log" 2>/dev/null; say "It stopped. What happened is in $HOME/ararya-install.log"; fi
        wait "$shown" 2>/dev/null || true
        [ -z "${awake:-}" ] || kill "$awake" 2>/dev/null || true
        rm -rf "$room"; exit $code
    }
    exec 3>&1 4>&2
    while [ ! -e "$room/answers" ]; do
        if ! kill -0 "$shown" 2>/dev/null; then
            [ -z "${awake:-}" ] || kill "$awake" 2>/dev/null || true
            if grep -qE "Failed to load configuration|could not connect|Failed to create" "$room/window.log"; then tail -5 "$room/window.log"; echo "The window could not open. Use ./install.sh --text"; rm -rf "$room"; exit 1; fi
            rm -rf "$room"; echo "Nothing was changed."; exit 0
        fi
        sleep 0.3
    done
    trap ended EXIT; trap 'exit 130' INT TERM
    read -r vim apps fox emulator ready pickcolor < <(python3 -Ic 'import json,sys
a=json.load(open(sys.argv[1])); b=lambda k,y,n: y if a.get(k) else n
print(b("nvim","yes","no"), b("apps",1,0), b("firefox",1,0), b("emulator",1,0), b("ready","yes","no"), a.get("theme") or "everblush")' "$room/answers")
    mapfile -t walls < <(python3 -Ic 'import json,sys; [print(w["path"]) for w in json.load(open(sys.argv[1])).get("walls", [])]' "$room/answers")
    say "Installing. The window shows how far it is."
    exec >> "$room/progress" 2>&1
fi
# the same questions as in the window. Enter takes what stands in the brackets
if [ -z "$room$yes${ARARYA_UPDATE:-}${ARARYA_SETUP:-}" ] && [ -t 0 ] && [ -t 1 ] && [ -n "$getpkg" ]; then
    yesno() { local a; read -rp "$1 " a; case ${a:-$2} in [yYjJ]*) return 0;; *) return 1;; esac; }
    if [ -z "$pickcolor" ] && [ ! -e "$conf/quickshell/settings.json" ]; then
        say "Colors:"; names | paste -sd' ' | fold -sw 72 | sed 's/^/   /'
        while :; do read -rp "Which one? [everblush] " pickcolor; pickcolor=${pickcolor:-everblush}; ! names | grep -qxF -- "$pickcolor" || break; echo "   There is no theme with that name."; done
    fi
    if [ -n "$apps" ] && [ -n "$(pacman -T "${videos[@]}")" ]; then yesno "Firefox and VLC too? [Y/n]" y || apps=""; fi
    if [ -z "$emulator" ] && [ -n "$(pacman -T "${machines[@]}")" ] && yesno "Virtual machines with Ararya Emulator? About 150 MB. [y/N]" n; then emulator=1; fi
    if [ "$vim" = auto ] && [ -e "$conf/nvim/init.lua" ] && ! grep -qF " $conf/nvim/init.lua" "${XDG_STATE_HOME:-$HOME/.local/state}/ararya/installed" 2>/dev/null && yesno "You have your own Neovim setup. Use ours? Yours goes to the backup. [y/N]" n; then vim=yes; fi
fi
# these stand in one place, so the other keeps what it is
if [ -z "$room" ] && [ -n "$plain" ]; then fox=0; pickcolor=${pickcolor:-$(palette)}; fi
step() { [ -z "$room" ] || echo "@step $*"; }
if [ "$apps" = 0 ]; then apps=""; fi; if [ "$fox" = 0 ]; then fox=""; fi; if [ "$emulator" = 0 ]; then emulator=""; fi
if [ -n "$getpkg" ]; then
    step 4 Fetching packages
    [ -z "$apps" ] || packages+=("${videos[@]}")
    [ -z "$emulator" ] || packages+=("${machines[@]}")
    get "${packages[@]}"
    if [ "$way" = native ]; then extras; fi
fi
if [ "$way" != arch ]; then
    for c in "Hyprland hyprland" "qs quickshell" kitty python3; do command -v ${c% *} >/dev/null || command -v ${c#* } >/dev/null || { echo "${c% *} is still missing, so the desktop would not start. Read the lines above."; exit 1; }; done
fi
# a computer that was only just set up: the clock, Bluetooth and so on are installed, but nobody turned them on
if { [ -n "$getpkg${ARARYA_SETUP:-}" ] || [ "$ready" = yes ]; } && [ "$ready" != no ] && [ -z "${ARARYA_UPDATE:-}" ]; then
    # with the window these were in the list already
    if [ -z "$room" ]; then
        mapfile -t lacks < <(care needs)
        if [ ${#lacks[@]} -eq 0 ]; then :
        elif [ "$ready" = yes ]; then say "Installing ${lacks[*]}"; sudo pacman -S --needed --noconfirm "${lacks[@]}" || echo "   That did not work. Later: ararya doctor fix"
        elif [ -t 0 ]; then say "This computer also lacks ${lacks[*]}"; get "${lacks[@]}" || echo "   Later: ararya doctor fix"
        else say "This computer also lacks ${lacks[*]}. Later: ararya doctor fix"; fi
    fi
    mapfile -t todo < <(care care)
    if [ ${#todo[@]} -gt 0 ]; then
        if [ -z "$ready" ]; then
            say "Not turned on yet:"; printf '   %s\n' "${todo[@]}"
            if [ -t 0 ]; then read -rp "Turn them on? [Y/n] " answer; case $answer in [nN]*) ready=no;; *) ready=yes;; esac; else echo "   Later: ararya doctor fix"; fi
        fi
        if [ "$ready" = yes ]; then step 71 Plugging everything in; say "Turning on what is missing"; ARARYA_ROOT="sudo${room:+ -n}" care ready || true; fi
    fi
    # Fedora and Debian turn on a new login screen themselves: then it was not in the list, and has no theme yet
    case " ${lacks[*]:-} " in *" sddm "*) ! greeter || ARARYA_ROOT="sudo${room:+ -n}" python3 -I "$here/config/quickshell/scripts/qylock.py" first new >/dev/null 2>&1 || echo "   The login screen has its plain look for now. Themes are in Settings, Lock and login";; esac
fi

# what we installed last time: checksum and file
known="${XDG_STATE_HOME:-$HOME/.local/state}/ararya/installed"
declare -A before now; kept=()
if [ -e "$known" ]; then while read -r sum file; do before[$file]=$sum; done < "$known"; fi
sum() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }
# put FROM TO: copy a file. What was there before goes to the backup, unless it is our own older version.
put() {
    local new cur="" old=${before[$2]:-}
    new=$(sum "$1"); now[$2]=$new
    if [ -e "$2" ]; then cur=$(sum "$2"); fi
    if [ "$cur" = "$new" ]; then return 0; fi
    if [ -n "$cur" ] && [ "$cur" != "$old" ]; then
        # you changed it. The shell's own files must fit together, so there the new one wins
        if [ -n "$old" ] && [[ $2 != "$conf/quickshell/"* ]]; then
            if [ "$new" != "$old" ]; then cp "$1" "$2.new"; kept+=("$2"); fi
            return 0
        fi
        mkdir -p "$backup/$(dirname "${2#"$HOME"/}")"; cp -a "$2" "$backup/${2#"$HOME"/}"
    fi
    mkdir -p "$(dirname "$2")"; cp "$1" "$2"
}
tree() { while IFS= read -r -d "" f; do put "$1/$f" "$2/${f#./}"; done < <(cd "$1" && find . -type f -print0); }

if [ -d "$conf/quickshell" ] && [ ! -e "$conf/quickshell/modules/drawers/Drawers.qml" ]; then
    say "Moving your other Quickshell setup to $backup"
    mkdir -p "$backup/.config"; mv "$conf/quickshell" "$backup/.config/quickshell"
fi
# choices for GTK and Firefox are kept by a service on the session bus. In a first console, or right after D-Bus came, there is none yet
bus=""
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ ! -S "${XDG_RUNTIME_DIR:-/nowhere}/bus" ] && command -v dbus-daemon >/dev/null; then
    how=--session; [ -e /etc/dbus-1/session.conf ] || [ -e /usr/share/dbus-1/session.conf ] || [ -z "${nixdesk:-}" ] || how="--config-file=$nixdesk/share/dbus-1/session.conf"
    { read -r DBUS_SESSION_BUS_ADDRESS; read -r bus; } < <(dbus-daemon "$how" --fork --print-address=1 --print-pid=1 2>/dev/null) || true
    if [ -n "$bus" ]; then export DBUS_SESSION_BUS_ADDRESS; else unset DBUS_SESSION_BUS_ADDRESS; fi
fi
step 72 Copying files
say "Copying files"
for d in quickshell hypr ararya-lock matugen kitty btop htop fastfetch gtk-3.0 gtk-4.0 xdg-desktop-portal; do tree "$here/config/$d" "$conf/$d"; done
tree "$here/data" "$data"
# Neovim: only when there is no other setup, or when you chose ours in the window
vi="$conf/nvim/init.lua"
if [ "$vim" = yes ] && [ -e "$vi" ] && [ -z "${before[$vi]:-}" ] && ! cmp -s "$vi" "$here/config/nvim/init.lua"; then
    mkdir -p "$backup/.config"; mv "$conf/nvim" "$backup/.config/nvim"
fi
if [ "$vim" = no ]; then :
elif [ ! -e "$vi" ] || [ -n "${before[$vi]:-}" ] || cmp -s "$vi" "$here/config/nvim/init.lua"; then
    while IFS= read -r -d "" f; do
        case $f in ./lua/themes/matugen.lua|./lazy-lock.json) [ -e "$conf/nvim/$f" ] && continue; mkdir -p "$(dirname "$conf/nvim/$f")"; cp "$here/config/nvim/$f" "$conf/nvim/$f";; *) put "$here/config/nvim/$f" "$conf/nvim/${f#./}";; esac
    done < <(cd "$here/config/nvim" && find . -type f -print0)
else say "You have your own Neovim setup, so it stays. Ours is in $here/config/nvim"; fi
chmod +x "$conf"/hypr/scripts/*.sh "$conf"/matugen/scripts/* "$conf"/quickshell/scripts/*.{sh,py} "$conf"/quickshell/scripts/bin/*
mkdir -p "$HOME/.local/bin"      # the command `ararya`, also outside of Hyprland
if [ ! -e "$HOME/.local/bin/ararya" ] || [ -L "$HOME/.local/bin/ararya" ]; then ln -sfn "$conf/quickshell/scripts/bin/ararya" "$HOME/.local/bin/ararya"; fi
if [ ! -e "$HOME/.vimrc" ]; then put "$here/config/vim/vimrc" "$HOME/.vim/vimrc"; fi
if [ -e "$conf/hypr/hyprland.conf" ]; then
    mkdir -p "$backup/.config/hypr"; mv "$conf/hypr/hyprland.conf" "$backup/.config/hypr/"      # the Lua file takes over
fi
. "$here/tools/prompt.sh"; prompt
[ -e "$conf/kitty/ararya.conf" ] || printf 'font_family Iosevka Nerd Font\nfont_size 12.0\nbackground_opacity 1.00\n' > "$conf/kitty/ararya.conf"
for f in "$conf/dolphinrc" "$conf/qt6ct/qt6ct.conf" "$conf/qt5ct/qt5ct.conf" "$data/user-places.xbel" "$conf/kdeglobals"; do
    [ ! -e "$f" ] || { mkdir -p "$backup/$(dirname "${f#"$HOME"/}")"; cp -a "$f" "$backup/${f#"$HOME"/}"; }
done
step 78 Building the Qt style
say "Building the Qt style"
[ "$way" != native ] || older
if [ "$way" = nix ] || [ "$way" = nixos ]; then echo "   Nix already built it into the Qt apps."
elif [ "$way" != arch ] && ! pkg-config --exists Qt6Widgets 2>/dev/null; then echo "   Qt cannot be built against here; Qt apps use Breeze instead."
else "$here/qtstyle/build.sh" || echo "   That did not work; Qt apps use Breeze instead."; fi
python3 -I "$conf/quickshell/scripts/icons.py" >/dev/null || true
python3 -W ignore "$here/tools/qt-look.py" "$HOME"
state=${XDG_STATE_HOME:-$HOME/.local/state}/dolphinstaterc      # which panels Dolphin shows
[ -e "$state" ] || put "$here/config/dolphin/dolphinstaterc" "$state"

font="$data/fonts/SpaceGrotesk[wght].ttf"
if [ ! -e "$font" ]; then
    say "Getting the Space Grotesk font (SIL Open Font License)"
    mkdir -p "$data/fonts"
    if curl -fsSL --connect-timeout 15 --max-time 120 -o "$font.part" "https://raw.githubusercontent.com/google/fonts/main/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf"; then mv "$font.part" "$font"; fc-cache -f "$data/fonts" || true
    else rm -f "$font.part"; echo "   Could not download it. The shell works without it; run this again later."; fi
fi

# parts of the shell that no longer exist, unless you changed them
for file in "${!before[@]}"; do
    if [ -z "${now[$file]:-}" ] && [[ $file == "$conf/quickshell/"* || $file == "$conf/hypr/parts/"* || $file == "$conf/nvim/lua/"* ]] && [ -f "$file" ] && [ "$(sum "$file")" = "${before[$file]}" ]; then rm "$file"; fi
done
mkdir -p "$(dirname "$known")"
for file in "${!now[@]}"; do printf '%s %s\n' "${now[$file]}" "$file"; done > "$known.part"; mv "$known.part" "$known"
touch "$conf/quickshell/shell.qml"       # a running shell loads again now that every file is there

# the portal for screen sharing reads its settings only when it starts; one that is sharing right now is left alone
share="$conf/hypr/xdph.conf"
if [ "${before[$share]:-}" != "${now[$share]:-}" ] && ! pw-dump 2>/dev/null | grep -q xdph-streaming; then systemctl --user try-restart xdg-desktop-portal-hyprland 2>/dev/null || true; fi

# the one for choosing files too: without this it finds our dialogs at the next login
portals="$conf/xdg-desktop-portal/hyprland-portals.conf"
if [ "${before[$portals]:-}" != "${now[$portals]:-}" ] && ! pw-dump 2>/dev/null | grep -q xdph-streaming; then
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
    systemctl --user try-restart xdg-desktop-portal 2>/dev/null || true
fi

step 84 Setting the lights
say "Setting the colors"
settings="$conf/quickshell/settings.json"
if [ -n "$pickcolor" ]; then
    python3 -Ic 'import json,sys,os
f=sys.argv[1]; d=json.load(open(f)) if os.path.exists(f) else {"welcome": True, "idleScreen": 12}
d["palette"]=sys.argv[2]; d["firefox"]=d["firefoxClean"]=sys.argv[3]=="1"
open(f+".part","w").write(json.dumps(d, indent=4)); os.replace(f+".part", f)' "$settings" "$pickcolor" "$fox"
fi
[ -e "$settings" ] || printf '{ "palette": "everblush", "welcome": true, "firefox": true, "firefoxClean": true, "idleScreen": 12 }\n' > "$settings"
theme=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("palette", "wallpaper"))' "$settings")
if [ "$theme" != wallpaper ] || [ ! -e "$conf/quickshell/colors.json" ]; then
    [ "$theme" != wallpaper ] || theme=everblush
    python3 "$conf/quickshell/scripts/palette.py" apply "$theme"
fi
# GTK and Firefox name a font that only GNOME brings, and then take any other one. A font of yours that is there stays
for k in "font-name=Space Grotesk 11" "monospace-font-name=Iosevka Nerd Font 11"; do
    now=$(gsettings get org.gnome.desktop.interface "${k%%=*}" 2>/dev/null | sed "s/^'//; s/ [0-9.]*'$//") || true
    [ -z "$now" ] || [ -n "$(fc-list "$now" 2>/dev/null)" ] || gsettings set org.gnome.desktop.interface "${k%%=*}" "${k#*=}" || true
done
if python3 -Ic 'import json,sys; sys.exit(not json.load(open(sys.argv[1])).get("firefox"))' "$settings"; then
    python3 -I "$conf/quickshell/scripts/firefox.py" on "$(python3 -Ic 'import json,sys; print(json.load(open(sys.argv[1])).get("font", "Space Grotesk"))' "$settings")" "$(python3 -Ic 'import json,sys; print("clean" if json.load(open(sys.argv[1])).get("firefoxClean") else "all")' "$settings")" >/dev/null || echo "   Firefox keeps its own look."
fi
if [ -n "$apps" ] && [ -z "${ARARYA_UPDATE:-}" ]; then
    # only where nothing else was chosen before
    defaults="$conf/mimeapps.list"; touch "$defaults"
    grep -q "^inode/directory=" "$defaults" || xdg-mime default org.kde.dolphin.desktop inode/directory || true
    if command -v firefox >/dev/null && ! grep -q "^x-scheme-handler/https=" "$defaults"; then xdg-mime default firefox.desktop x-scheme-handler/http x-scheme-handler/https text/html || true; fi
    if command -v vlc >/dev/null; then for t in video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo; do grep -q "^$t=" "$defaults" || xdg-mime default vlc.desktop "$t" || true; done; fi
fi
# a double click on a program for Windows, Android or macOS, unless you chose another app for them
touch "$conf/mimeapps.list"; command -v update-desktop-database >/dev/null && update-desktop-database -q "$data/applications" || true
! command -v update-mime-database >/dev/null || update-mime-database "$data/mime" >/dev/null 2>&1 || true
for t in application/x-ararya-program application/vnd.microsoft.portable-executable application/x-ms-dos-executable application/x-msdownload application/x-msi application/vnd.android.package-archive application/x-apple-diskimage; do
    grep -q "^$t=" "$conf/mimeapps.list" || xdg-mime default ararya-runner.desktop "$t" 2>/dev/null || true
done
if [ ${#walls[@]} -gt 0 ]; then
    step 90 Hanging the posters
    python3 -I "$conf/quickshell/scripts/walls.py" get "${walls[@]}" | python3 -Iuc 'import json,sys
at=0
for l in sys.stdin:
    d=json.loads(l)
    if d.get("total") and d["got"]*100//d["total"]>at and sys.argv[1]:
        at=d["got"]*100//d["total"]; print("@step", 90+at//11, "Hanging the posters,", at, "percent")
    if d.get("done"): print(len(d["files"]), "wallpapers are in Pictures/Wallpapers.", d.get("error",""))' "$room" || echo "   The wallpapers did not arrive. There are more in Settings."
fi
[ ! -d "$backup" ] || say "Your old files are in $backup"
if [ ${#kept[@]} -gt 0 ]; then
    say "You changed these files, so they stay as they are. The new version is next to them, ending in .new:"
    printf '   %s\n' "${kept[@]}"
fi
[ -z "$bus" ] || { kill "$bus" 2>/dev/null || true; unset DBUS_SESSION_BUS_ADDRESS; }
[ -z "${ARARYA_UPDATE:-}" ] || exit 0
step 99 Looking whether everything works
say "Check-up"
# without a desktop its portal could not start, which says nothing about the computer
[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || systemctl --user reset-failed 'xdg-desktop-portal*' 2>/dev/null || true
care report ${room:+--marks} || true
if [ -z "$room" ] && grep -qx 0x10de /sys/bus/pci/devices/*/vendor 2>/dev/null && [ "$way" = arch ] && ! pacman -Qq nvidia-utils >/dev/null 2>&1; then say "There is an NVIDIA card here. Its driver: ~/.local/bin/ararya install drivers"; fi
say "Done. $(next) Rara is waiting to show you around."
# from a console the way in is the login screen, and that opens at the next start
if [ -z "$room$yes${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ -t 0 ] && [ -t 1 ] && greeter && ! systemctl is-active -q display-manager; then
    read -rp "Restart the computer now? [Y/n] " answer; case $answer in [nN]*) ;; *) sudo systemctl reboot;; esac
fi
