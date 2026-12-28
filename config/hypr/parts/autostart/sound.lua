-- Sound and what belongs to it. systemd starts these itself; a system without it, or where its units cannot start, needs them from here.
-- Not with a [ in front: Hyprland takes that for window rules
hl.on("hyprland.start", function()
    hl.exec_cmd("if ! test -d /run/systemd/system || systemctl --user is-failed -q pipewire.socket || { sleep 2; wpctl status >/dev/null 2>&1; systemctl --user is-failed -q pipewire.socket; }; then "
        .. "pgrep -u $(id -u) -x pipewire >/dev/null || { pipewire & sleep 1; wireplumber & }; fi; "
        .. "sleep 3; pactl info >/dev/null 2>&1 || pgrep -u $(id -u) -f '(^|/)[.]?pipewire-pulse' >/dev/null || exec pipewire-pulse")
end)
