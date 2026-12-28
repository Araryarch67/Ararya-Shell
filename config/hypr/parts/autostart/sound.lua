-- Sound and what belongs to it. systemd starts these itself; a system without it needs them from here
hl.on("hyprland.start", function()
    hl.exec_cmd("[ -d /run/systemd/system ] || pgrep -u $(id -u) -x pipewire >/dev/null || { pipewire & sleep 1; pipewire-pulse & wireplumber & }")
end)
