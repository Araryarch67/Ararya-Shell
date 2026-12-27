-- A full screen HDR video must not switch the screen to HDR by itself: it goes black for a moment
-- and many laptop screens turn dim. HDR stays a choice in Settings, Displays.
hl.config({
    render = {
        cm_auto_hdr = 0,
        -- in HDR with a brightness of its own, Hyprland drew everything twice, and people saw black boxes and flicker
        keep_unmodified_copy = 0,
    },
})
