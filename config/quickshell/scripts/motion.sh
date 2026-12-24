#!/bin/sh
# motion.sh calm|lively    windows and workspaces fade instead of moving, and apps are told that you prefer less motion.
# lively reads the Hyprland config again, which brings back what is set there.
case "$1" in
    calm)
        hyprctl eval '
            for _, leaf in ipairs({ "windows", "windowsIn", "windowsOut", "windowsMove", "layers", "layersIn", "layersOut", "zoomFactor" }) do hl.animation({ leaf = leaf, enabled = false }) end
            for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut", "specialWorkspace" }) do hl.animation({ leaf = leaf, enabled = true, speed = 2, bezier = "default", style = "fade" }) end' >/dev/null
        gsettings set org.gnome.desktop.interface enable-animations false;;
    lively)
        hyprctl reload >/dev/null
        gsettings reset org.gnome.desktop.interface enable-animations;;
esac
