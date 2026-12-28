-- Tells systemd and D-Bus about this session, so portals find the screen
hl.on("hyprland.start", function()
    -- GTK apps have a switch of their own for pasting with the wheel, and follow this one
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-enable-primary-paste " .. tostring(hl.get_config("misc.middle_click_paste") == true))
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY PATH XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE QT_PLUGIN_PATH QT_QPA_PLATFORMTHEME XCURSOR_SIZE XCURSOR_THEME; systemctl --user try-restart xdg-desktop-portal-hyprland xdg-desktop-portal")
    -- without systemd: what you turned on in Ararya Dev starts with your session
    hl.exec_cmd("test -d /run/systemd/system || /usr/local/lib/ararya/services/systemctl --user default")
    -- Documents, Pictures and the others, where no other desktop made them
    hl.exec_cmd("test -e ${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs || xdg-user-dirs-update")
    -- an installation from a console can not always leave its choice for GTK and Firefox: then it is made here
    hl.exec_cmd("t=${XDG_DATA_HOME:-$HOME/.local/share}/themes/Ararya/gtk-3.0/gtk.css; s=org.gnome.desktop.interface; test -e $t || exit 0; case $(gsettings get $s gtk-theme) in \"'Adwaita'\"|\"''\") "
        .. "gsettings set $s gtk-theme Ararya; if grep -q adw-gtk3-dark $t; then gsettings set $s color-scheme prefer-dark; else gsettings set $s color-scheme prefer-light; fi;; esac")
end)
