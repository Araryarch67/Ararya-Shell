# Ararya Shell for NixOS. install.sh puts this folder in /etc/nixos/ararya and adds it to the imports of configuration.nix.
# With a flake: copy it next to your flake.nix and add ./ararya to the modules. The settings in your home folder come from install.sh.
{ config, pkgs, lib, ... }:
let
  # Hyprland reads the Lua settings of the shell from 0.57 on. An older NixOS takes these programs from a newer one
  new = if lib.versionAtLeast pkgs.hyprland.version "0.57" then pkgs
    else import (fetchTarball "https://channels.nixos.org/nixos-26.11/nixexprs.tar.xz") { inherit (pkgs.stdenv.hostPlatform) system; config = config.nixpkgs.config; };
  p = import ./packages.nix { pkgs = new; };
  soft = lib.mkDefault;
  # looks of the login screen that install.sh put here
  login = ./login;
  looks = lib.optionals (builtins.pathExists login) (map (name: pkgs.runCommand "sddm-${name}" { } ''
    mkdir -p $out/share/sddm/themes; cp -r ${login}/${name} $out/share/sddm/themes/${name}
  '') (builtins.attrNames (builtins.readDir login)));
  # Store, Updates and the check-up ask for packages as on Arch; this answers with Nix
  answers = pkgs.runCommand "ararya-packages" { } ''
    mkdir -p $out/libexec/ararya $out/bin; cp ${./compat/pacman} $out/libexec/ararya/pacman; cp ${./compat/names.tsv} $out/libexec/ararya/names.tsv
    chmod +x $out/libexec/ararya/pacman; substituteInPlace $out/libexec/ararya/pacman --replace-fail "/usr/bin/env python3" "${pkgs.python3}/bin/python3"
    ln -s $out/libexec/ararya/pacman $out/bin/pacman; ln -s $out/libexec/ararya/pacman $out/bin/checkupdates
  '';
in {
  programs.hyprland = { enable = true; package = new.hyprland; portalPackage = new.xdg-desktop-portal-hyprland; };
  services.displayManager.sddm = {
    enable = soft (!(config.services.displayManager.gdm.enable or false) && !(config.services.greetd.enable or false));
    wayland.enable = soft true;
    package = soft pkgs.kdePackages.sddm;
    extraPackages = with pkgs.kdePackages; [ qtmultimedia qt5compat qtsvg qtvirtualkeyboard ];
  } // lib.optionalAttrs (looks != [ ]) { theme = soft (builtins.head (builtins.attrNames (builtins.readDir login))); };
  services.displayManager.defaultSession = soft "hyprland";

  networking.networkmanager.enable = soft true;
  hardware.bluetooth.enable = soft true;
  hardware.graphics.enable = soft true;
  services.blueman.enable = soft true;
  services.pipewire = { enable = soft true; pulse.enable = soft true; alsa.enable = soft true; jack.enable = soft true; wireplumber.enable = soft true; };
  security.rtkit.enable = soft true;
  security.polkit.enable = true;
  # newer versions leave this one out, and then nothing can ask for the password
  security.wrappers.pkexec = { enable = lib.mkForce true; setuid = lib.mkDefault true; owner = lib.mkDefault "root"; group = lib.mkDefault "root"; source = lib.mkDefault "${pkgs.polkit.bin}/bin/pkexec"; };
  services.upower.enable = soft true;
  services.power-profiles-daemon.enable = soft (!(config.services.tlp.enable or false) && !(config.services.tuned.enable or false));
  services.udisks2.enable = soft true;
  services.fstrim.enable = soft true;
  services.gnome.gnome-keyring.enable = soft true;
  programs.dconf.enable = soft true;
  programs.kdeconnect.enable = soft true;
  zramSwap.enable = soft true;
  xdg.portal = { enable = true; extraPortals = [ pkgs.xdg-desktop-portal-gtk ]; };
  fonts.packages = p.fonts;
  fonts.fontDir.enable = soft true;

  # programs that look in /usr/bin and /bin find what is on the PATH, and programs for other distributions run
  services.envfs.enable = soft true;
  programs.nix-ld.enable = soft true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  environment.systemPackages = p.tools ++ [ p.pactl ] ++ lib.optionals (builtins.pathExists ./apps) p.apps ++ looks ++ [ answers ];
  environment.pathsToLink = [ "/share" "/libexec" ];
  environment.etc."ararya/packages".text = p.arch;
  environment.etc."ararya/style".text = "Qt programs have the style built in\n";
  environment.sessionVariables = { GI_TYPELIB_PATH = p.typelibs; GSETTINGS_SCHEMA_DIR = p.schemas; };
  # the same places as on other distributions
  systemd.tmpfiles.rules = [ "d /usr/share 0755 root root -" "L+ /usr/share/hypr - - - - ${new.hyprland}/share/hypr" ]
    ++ map (d: "L+ /usr/share/${d} - - - - /run/current-system/sw/share/${d}") [ "applications" "icons" "mime" "themes" "sounds" "wayland-sessions" ];
}
