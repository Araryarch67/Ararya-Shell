-- X11 programs

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Shows windows to X11 programs that share the screen (Zoom, old Discord); never seen itself
hl.window_rule({
    name  = "xwayland-video-bridge",
    match = { class = "xwaylandvideobridge" },
    no_initial_focus = true, no_focus = true, no_anim = true, no_blur = true, max_size = { 1, 1 }, opacity = 0.0,
})
