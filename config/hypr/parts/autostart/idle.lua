-- Dims, locks and sleeps when nobody is here
hl.on("hyprland.start", function()
    -- some systems are not ready for it in the first seconds after the login: then it ends with 1, and gets another try
    hl.exec_cmd("cd ~/.config/hypr && { [ -e idle-data.conf ] || : > idle-data.conf; }; n=0; while hypridle > $XDG_RUNTIME_DIR/hypridle.log 2>&1; [ $? = 1 ] && [ $n -lt 5 ]; do n=$((n+1)); cp $XDG_RUNTIME_DIR/hypridle.log $XDG_RUNTIME_DIR/hypridle.last; sleep 4; done")
end)
