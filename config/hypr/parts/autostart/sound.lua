-- Sound and what belongs to it. systemd starts these itself; a system without it, or without the one that most apps talk to, needs them from here
hl.on("hyprland.start", function()
    hl.exec_cmd("[ -d /run/systemd/system ] || pgrep -u $(id -u) -x pipewire >/dev/null || { pipewire & sleep 1; wireplumber & }; "
        .. "sleep 3; pactl info >/dev/null 2>&1 || pgrep -u $(id -u) -f '(^|/)[.]?pipewire-pulse' >/dev/null || exec pipewire-pulse")
end)
