-- What you see before the shell is there, and after the lock screen crashed
hl.config({
    misc = {
        disable_hyprland_logo      = true, -- the shell draws the wallpaper; without this the logo flashes first
        disable_splash_rendering   = true,
        force_default_wallpaper    = 0,
        background_color           = "rgb(0c0d10)",
        allow_session_lock_restore = true, -- lets hyprlock take over if the lock screen crashes
    },
})
