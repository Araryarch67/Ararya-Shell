# Ararya Shell's programs for distributions that do not have them: install.sh builds "desktop" and "gl" from this.
{ pkgs ? import (fetchTarball "https://channels.nixos.org/nixos-26.11/nixexprs.tar.xz") { config.allowUnfree = true; } }:
let p = import ./packages.nix { inherit pkgs; };
in {
  desktop = pkgs.buildEnv {
    name = "ararya-desktop";
    paths = p.tools ++ p.fonts ++ p.compositor;
    pathsToLink = [ "/bin" "/share" "/lib/systemd" "/lib/locale" "/libexec" "/etc" ];
    ignoreCollisions = true;
    postBuild = ''
      mkdir -p $out/share/ararya
      { echo "export GI_TYPELIB_PATH=${p.typelibs}"; echo "export GSETTINGS_SCHEMA_DIR=${p.schemas}"
        # a system without a desktop may have no settings for fonts at all
        echo "[ -e /etc/fonts/fonts.conf ] || export FONTCONFIG_FILE=${pkgs.makeFontsConf { fontDirectories = p.fonts; }}"; } > $out/share/ararya/env
      touch $out/share/ararya/style      # its Qt programs have the style built in
      cat > $out/share/ararya/packages <<'P'
      ${p.arch}
      P
    '';
  };
  apps = pkgs.buildEnv { name = "ararya-apps"; paths = p.apps; ignoreCollisions = true; };
  # for a system that has one of the two already
  firefox = pkgs.buildEnv { name = "ararya-firefox"; paths = p.browser; };
  vlc = pkgs.buildEnv { name = "ararya-vlc-only"; paths = p.player; };
  # the drivers that go with it, where programs from Nix look for them: /run/opengl-driver
  gl = pkgs.buildEnv { name = "ararya-gl"; paths = [ pkgs.mesa ] ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [ pkgs.intel-media-driver ]; ignoreCollisions = true; };
}
