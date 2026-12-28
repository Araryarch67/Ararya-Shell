# What Ararya Shell needs, by its name in nixpkgs. For NixOS (module.nix) and for other distributions (default.nix).
{ pkgs }:
let
  inherit (pkgs) lib;
  # a name that this nixpkgs does not have is left out instead of stopping everything; the ones in "must" have to be there
  find = name:
    let r = builtins.tryEval (let p = lib.attrByPath (lib.splitString "." name) null pkgs; in if p == null then null else builtins.seq p.outPath p);
    in if r.success then r.value else null;
  may = names: lib.filter (p: p != null) (map find names);
  must = names: map (n: let p = find n; in if p == null then throw "nixpkgs has no ${n}" else p) names;
  qml = with pkgs.kdePackages; [ qtmultimedia qt5compat qtsvg qtimageformats qtvirtualkeyboard ];
in rec {
  # the shell also uses these parts of Qt, which quickshell does not bring along
  quickshell = pkgs.symlinkJoin {
    name = "ararya-quickshell";
    paths = [ pkgs.quickshell ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for f in $out/bin/*; do
        wrapProgram $f \
          --prefix NIXPKGS_QT6_QML_IMPORT_PATH : ${lib.makeSearchPath "lib/qt-6/qml" qml} \
          --prefix QML2_IMPORT_PATH : ${lib.makeSearchPath "lib/qt-6/qml" qml} \
          --prefix QT_PLUGIN_PATH : ${lib.makeSearchPath "lib/qt-6/plugins" qml}
      done
      [ -e $out/bin/qs ] || ln -s quickshell $out/bin/qs
    '';
  };
  # the Qt style of the shell for the Qt of these programs, and the parts that read its colors. Only programs from here get it:
  # another Qt in the same program would crash it
  source = if builtins.pathExists ./qtstyle then ./qtstyle else ../../qtstyle;
  style = v: base: pkgs.stdenv.mkDerivation {
    name = "ararya-style-qt${v}"; src = source; nativeBuildInputs = [ pkgs.pkg-config ]; buildInputs = [ base ]; dontWrapQtApps = true;
    buildPhase = "OUT=$out/lib/ararya-qt${v}/styles QT=${v} bash build.sh"; installPhase = "test -e $out/lib/ararya-qt${v}/styles/*.so";
  };
  plugins6 = [ "${style "6" pkgs.kdePackages.qtbase}/lib/ararya-qt6" ] ++ map (p: "${p}/lib/qt-6/plugins") (may [ "kdePackages.qt6ct" "kdePackages.breeze" "kdePackages.qtsvg" ]);
  plugins5 = [ "${style "5" pkgs.libsForQt5.qtbase}/lib/ararya-qt5" ] ++ map (p: "${p}/${pkgs.libsForQt5.qtbase.qtPluginPrefix}") (may [ "libsForQt5.qt5ct" "libsForQt5.qtsvg" ]);
  dressed = plugins: p: pkgs.symlinkJoin {
    name = "ararya-${lib.getName p}"; paths = [ p ]; nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for f in $out/bin/*; do wrapProgram $f --prefix QT_PLUGIN_PATH : ${lib.concatStringsSep ":" plugins}; done
      # these start the program by its place
      for f in $out/share/applications/*.desktop $out/share/dbus-1/services/*.service; do
        [ -e "$f" ] || continue; cp --remove-destination "$(readlink -f "$f")" "$f"; chmod +w "$f"; sed -i "s#${p}/bin/#$out/bin/#g" "$f"
      done
    '';
  };
  python = pkgs.python3.withPackages (p: [ p.pygobject3 ]);
  # Python asks NetworkManager through these
  typelibs = lib.makeSearchPath "lib/girepository-1.0" [ (lib.getLib pkgs.networkmanager) (lib.getLib pkgs.glib) pkgs.gobject-introspection ];
  schemas = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas";

  # Hyprland itself is not in the list: on NixOS its own module brings it
  tools = [ quickshell python ] ++ must [ "matugen" "hyprlock" "hypridle" "kitty" "jq" "git" "curl" "grim" "slurp" "wl-clipboard" ] ++ may [
    "hyprpolkitagent" "hyprsunset" "starship" "neovim" "ripgrep" "lazygit" "nodejs" "tree-sitter" "unzip" "_7zz" "fastfetch" "btop" "htop" "vim"
    "kdePackages.ffmpegthumbs" "kdePackages.kio-extras" "kdePackages.breeze" "kdePackages.breeze-icons"
    "kdePackages.qt6ct" "kdePackages.qtwayland" "libsForQt5.qt5ct" "pavucontrol" "networkmanagerapplet" "blueman" "brightnessctl"
    "fontconfig" "fd" "poppler-utils" "wf-recorder" "tesseract" "pciutils" "libnotify" "xdg-utils" "alsa-utils" "libsecret" "restic" "sshfs" "ffmpeg"
    "dosfstools" "efibootmgr" "gcc" "pkg-config" "xdg-user-dirs" "xrandr" "mesa-demos" "glib" "psmisc" "procps" "file" "coreutils" "findutils" "gnugrep" "gnused" "gawk" "sound-theme-freedesktop"
    "adwaita-icon-theme" "adw-gtk3" "tela-circle-icon-theme" "shared-mime-info" "desktop-file-utils" "hicolor-icon-theme"
  ] ++ map (dressed plugins6) (may [ "kdePackages.dolphin" "kdePackages.ark" ]);
  browser = may [ "firefox" ];
  player = map (dressed plugins5) (may [ "vlc" ]);
  apps = browser ++ player;
  fonts = must [ "material-symbols" "nerd-fonts.iosevka" "noto-fonts" ] ++ may [ "nerd-fonts.jetbrains-mono" "noto-fonts-color-emoji" "noto-fonts-cjk-sans" ];
  # for a distribution that has no Hyprland that is new enough
  compositor = must [ "hyprland" "xdg-desktop-portal" "xdg-desktop-portal-hyprland" "xdg-desktop-portal-gtk" ] ++ may [ "hyprland-guiutils" "pipewire" "wireplumber" "xwayland" "dbus" "glibcLocalesUtf8" "cacert" "dconf" "tzdata.out" ] ++ [ pactl gsettings setpriv ];
  # keeps what it is told: without dconf it forgets everything when it ends
  gsettings = lib.hiPrio (pkgs.runCommand "ararya-gsettings" { nativeBuildInputs = [ pkgs.makeWrapper ]; } "mkdir -p $out/bin; makeWrapper ${lib.getBin pkgs.glib}/bin/gsettings $out/bin/gsettings --prefix GIO_EXTRA_MODULES : ${lib.getLib pkgs.dconf}/lib/gio/modules");
  # the shell starts its helpers with these. Gentoo and Guix System leave out setpriv, and those of Alpine know less. Not all of util-linux: su and mount have to stay those of the system
  setpriv = pkgs.runCommand "ararya-setpriv" { } "mkdir -p $out/bin; for p in setpriv setsid flock lsblk findmnt; do ln -s ${lib.getBin pkgs.util-linux}/bin/$p $out/bin/$p; done";
  # only the command: it must not start PulseAudio itself, PipeWire answers here
  pactl = pkgs.runCommand "ararya-pactl" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    mkdir -p $out/bin; echo "autospawn = no" > $out/client.conf; makeWrapper ${pkgs.pulseaudio}/bin/pactl $out/bin/pactl --set PULSE_CLIENTCONFIG $out/client.conf
  '';
  # names on Arch of what all this stands for: Ararya Store and the check-up then do not ask for it
  arch = ''
    hyprland hyprlock hypridle hyprpolkitagent quickshell matugen xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    qt6-multimedia qt6-multimedia-ffmpeg qt6-5compat qt6-svg qt6-wayland qt5-wayland qt6-imageformats qt6-virtualkeyboard qt6-base qt5ct qt6ct breeze
    kitty starship neovim ripgrep lazygit nodejs npm tree-sitter-cli jq unzip 7zip dolphin ark ffmpegthumbs kio-extras fastfetch btop htop vim
    pipewire wireplumber pipewire-pulse pipewire-jack jack pavucontrol networkmanager network-manager-applet bluez blueman upower power-profiles-daemon brightnessctl
    fd poppler grim slurp wl-clipboard wf-recorder hyprsunset tesseract tesseract-data-eng pacman-contrib pciutils libnotify xdg-utils udisks2
    python-gobject alsa-utils libsecret restic sshfs dosfstools efibootmgr python gcc pkgconf xdg-user-dirs rtkit wireless-regdb adwaita-cursors
    xorg-xrandr mesa-utils adw-gtk-theme tela-circle-icon-theme-standard ttf-material-symbols-variable ttf-iosevka-nerd ttf-jetbrains-mono-nerd
    noto-fonts noto-fonts-emoji noto-fonts-cjk cage sddm gnome-keyring zram-generator bluez-utils
  '';
}
