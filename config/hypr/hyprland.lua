-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/configuring/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")


-- The shell shows mistakes in this config (modules/dialogs/ConfigErrors.qml). When it does not run, Hyprland does it.
do
    local p = io.popen("pgrep -u $(id -u) -x 'qs|quickshell'")
    local on = p and p:read("l")
    if p then p:close() end
    hl.config({ debug = { suppress_errors = on ~= nil } })
end

-- Changes from Ararya Shell Settings > Hyprland; must stay above everything else
pcall(require, "gui")
-- Shortcut changes from Ararya Shell Settings; must come before the first hl.bind
pcall(require, "shortcuts")


------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
-- Display modes (SUPER + P) and monitor settings from Ararya Shell Settings
pcall(require, "displays")
pcall(require, "x11") -- X11 apps follow the scale of the screen in use


---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
-- (Ararya Shell Settings > Default apps writes apps-data.lua)
package.loaded["apps-data"] = nil
local okApps, apps = pcall(require, "apps-data")
if not okApps or type(apps) ~= "table" then apps = {} end
local terminal    = apps.terminal or "kitty"
local fileManager = apps.files or "dolphin"
local browser     = apps.browser or "firefox"
local menu        = "qs ipc call launcher toggle || wofi --show drun --allow-images"


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/configuring/core/autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
-- hl.on("hyprland.start", function () 
--   hl.exec_cmd(terminal)
--   hl.exec_cmd("nm-applet")
--   hl.exec_cmd("waybar & hyprpaper & firefox")
-- end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/configuring/core/environment-variables/

-- The mouse cursor, from Ararya Shell Settings > Appearance. The theme itself is "default" in ~/.local/share/icons
local hasCursor, mouse = pcall(require, "cursor-data")
local mouseSize = tostring(hasCursor and type(mouse) == "table" and mouse.size or 24)
hl.env("XCURSOR_SIZE", mouseSize)
hl.env("HYPRCURSOR_SIZE", mouseSize)
hl.env("QT_PLUGIN_PATH", os.getenv("HOME") .. "/.local/lib/qt6/plugins") -- the "Ararya" Qt style
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct") -- dikenali qt5ct dan qt6ct

-- The graphics card for all apps, from Ararya Shell Settings > Drivers
local hasGpu, gpu = pcall(require, "gpu-data")
if hasGpu and type(gpu) == "table" then for k, v in pairs(gpu) do hl.env(k, v) end end

-- Questions of Hyprland itself ("not responding") are asked by the shell: scripts/bin comes first
local shellBin = os.getenv("HOME") .. "/.config/quickshell/scripts/bin"
-- Programs that would otherwise run blurry or blank on Wayland
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")     -- Discord, VS Code, Slack
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")         -- Java programs stay grey without it
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
if not path:find(shellBin, 1, true) then hl.env("PATH", shellBin .. ":" .. path) end


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/configuring/core/config-options/
hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 20,

        border_size = 4,

        col = {
            active_border   = "rgba(33ccffff)", -- cadangan; matugen menimpanya lewat colors.lua
            inactive_border = "rgba(595959aa)",
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur = {
            enabled   = true,
            size      = 3,
            passes    = 1,
            vibrancy  = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Default curves and animations, see https://wiki.hypr.land/configuring/core/animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

-- Default springs
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

-- Ararya Shell motion: springs for what moves, soft curves for what fades
hl.curve("land",    { type = "spring", mass = 1, stiffness = 210, damping = 23 })              -- opens with a slight settle
hl.curve("glide",   { type = "spring", mass = 1, stiffness = 190, damping = 27 })              -- moves and resizes, no bounce
hl.curve("leave",   { type = "bezier", points = { {0.3, 0},    {0.8, 0.15} } })                -- gathers speed on the way out
hl.curve("soft",    { type = "bezier", points = { {0.2, 0},    {0, 1}      } })                -- Material 3 "standard"
hl.curve("sweep",   { type = "bezier", points = { {0.3, 0},    {0.1, 1}    } })                -- same feel as the wallpaper reveal

hl.animation({ leaf = "global",           enabled = true, speed = 8,   bezier = "soft" })
hl.animation({ leaf = "border",           enabled = true, speed = 4,   bezier = "soft" })
hl.animation({ leaf = "windows",          enabled = true, speed = 5,   spring = "glide" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 5,   spring = "land",  style = "popin 72%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.4, bezier = "leave", style = "popin 78%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 5,   spring = "glide" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3,   bezier = "soft" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 2.6, bezier = "soft" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.2, bezier = "leave" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.5, bezier = "soft" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3.5, bezier = "soft",  style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2,   bezier = "leave", style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2.4, bezier = "soft" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 1.8, bezier = "leave" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 5.5, bezier = "sweep", style = "slide" })
hl.animation({ leaf = "workspacesIn",     enabled = true, speed = 5.5, bezier = "sweep", style = "slide" })
hl.animation({ leaf = "workspacesOut",    enabled = true, speed = 5.5, bezier = "sweep", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4.5, bezier = "sweep", style = "slidefadevert 25%" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

-- Ref https://wiki.hypr.land/configuring/core/rules/workspace-rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

----------------
----  MISC  ----
----------------

hl.config({
    -- X11 apps draw at the real resolution, so they stay sharp on a scaled screen
    -- (their size comes from scripts/x11-scale.sh)
    xwayland = {
        force_zero_scaling = true,
    },

    -- A full screen HDR video must not switch the screen to HDR by itself: it goes black for a moment
    -- and many laptop screens turn dim. HDR stays a choice in Settings, Displays.
    render = {
        cm_auto_hdr = 0,
        -- in HDR with a brightness of its own, Hyprland drew everything twice, and people saw black boxes and flicker
        keep_unmodified_copy = 0,
    },

    misc = {
        allow_session_lock_restore = true, -- lets hyprlock take over if the lock screen crashes
        force_default_wallpaper = 0,
        disable_splash_rendering = true,
        disable_hyprland_logo   = true,  -- the shell draws the wallpaper; without this the logo flashes first
        background_color        = "rgb(0c0d10)",
        key_press_enables_dpms  = true,  -- any key or a move of the mouse wakes a dark screen, also when hypridle has died
        mouse_move_enables_dpms = true,
    },
})


----------------
---- LAYERS ----
----------------

hl.config({
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true, -- Set to false to make newly mapped top layers render below existing covering fullscreen window
    },
})


---------------
---- INPUT ----
---------------

local kb = require("keyboard")     -- the layout this computer was installed with
hl.config({
    input = {
        kb_layout  = kb.layout,
        kb_variant = kb.variant,
        kb_model   = kb.model,
        kb_options = kb.options,
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = true,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})
-- The rest of the touchpad gestures belong to the shell
for _, g in ipairs({ { 3, "up", "overview toggle" }, { 3, "down", "dashboard toggle" }, { 4, "up", "launcher toggle" }, { 4, "down", "quick toggle" } }) do
    hl.gesture({ fingers = g[1], direction = g[2], action = function() hl.exec_cmd("qs ipc call " .. g[3]) end })
end
-- 4 fingers left and right: the volume follows them
local slid = 0
hl.gesture({ fingers = 4, direction = "horizontal", action = {
    start = function() slid = 0 end,
    update = function(e)
        slid = slid + (e.delta and e.delta.x or 0)
        if math.abs(slid) >= 40 then hl.exec_cmd("qs ipc call sound step " .. (slid > 0 and 1 or -1)); slid = 0 end
    end,
} })



---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
local closeWindowBind = hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Windows: Close window" })
-- closeWindowBind:set_enabled(false)
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("qs ipc call session toggle || hyprctl dispatch 'hl.dsp.exit()'"), { description = "System: Log out, restart or shut down" })
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager), { description = "Apps: File manager" })
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }), { description = "Windows: Toggle floating" })
hl.bind(mainMod .. " + A", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Windows: Toggle full screen" })
-- Super alone; "release" keeps it quiet when Super is part of another shortcut
hl.bind(mainMod .. " + Super_L", hl.dsp.exec_cmd(menu), { release = true, description = "Apps: Launcher" })
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pseudo(), { description = "Windows: Toggle pseudo" })
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"), { description = "Windows: Toggle split" })    -- dwindle only

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }), { description = "Windows: Move focus" })
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Windows: Move focus" })
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }), { description = "Windows: Move focus" })
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }), { description = "Windows: Move focus" })
-- The window changes places with its neighbour; a floating one moves a bit
for key, way in pairs({ left = { -60, 0 }, right = { 60, 0 }, up = { 0, -60 }, down = { 0, 60 } }) do
    hl.bind(mainMod .. " + SHIFT + " .. key, function()
        local w = hl.get_active_window()
        if not w then return end
        if w.floating then hl.dispatch(hl.dsp.window.move({ x = way[1], y = way[2], relative = true }))
        else hl.dispatch(hl.dsp.window.swap({ direction = key })) end
    end, { repeating = true, description = "Windows: Swap window with its neighbour" })
end

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = kb.digit(i % 10) -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}), { description = "Workspaces: Go to workspace" })
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }), { description = "Workspaces: Send window to workspace" })
    hl.bind(mainMod .. " + ALT + " .. key,       hl.dsp.window.move({ workspace = i }), { description = "Workspaces: Send window to workspace" })
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"), { description = "Workspaces: Toggle scratchpad" })
hl.bind(mainMod .. " + ALT + S",   hl.dsp.window.move({ workspace = "special:magic" }), { description = "Workspaces: Send window to scratchpad" })

-- Send every key to the app, for virtual machines and remote desktops. The same keys bring the shortcuts back
hl.bind(mainMod .. " + SHIFT + Escape", function()
    hl.dispatch(hl.dsp.submap("passthru"))
    hl.exec_cmd("notify-send -a 'Ararya Shell' 'All keys go to the app' 'Super + Shift + Esc brings your shortcuts back'")
end, { description = "System: Send all keys to the app" })
hl.define_submap("passthru", function()
    hl.bind(mainMod .. " + SHIFT + Escape", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("notify-send -a 'Ararya Shell' 'Your shortcuts are back'")
    end, { description = "System: Send all keys to the app" })
end)

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Workspaces: Cycle workspaces" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Workspaces: Cycle workspaces" })

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Windows: Drag window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Windows: Resize window" })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Media: Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true, description = "Media: Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true, description = "Media: Mute sound" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true, description = "Media: Mute microphone" })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("~/.config/quickshell/scripts/light.sh up"),                  { locked = true, repeating = true, description = "Media: Brighten screen" })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("~/.config/quickshell/scripts/light.sh down"),                  { locked = true, repeating = true, description = "Media: Dim screen" })

hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -q -d '*::kbd_backlight' set 20%+"), { locked = true, repeating = true, description = "Media: Brighten keyboard" })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl -q -d '*::kbd_backlight' set 20%-"), { locked = true, repeating = true, description = "Media: Dim keyboard" })
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("qs ipc call session toggle"), { description = "System: Power button" })   -- the shell keeps it from switching off at once

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Media: Next track" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Media: Play/pause" })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Media: Play/pause" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Media: Previous track" })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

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

-- A film or a game with a controller does not count as "nobody is here"
hl.window_rule({
    name  = "awake-in-fullscreen",
    match = { fullscreen = true },
    idle_inhibit = "fullscreen",
})

-- The small video of a browser floats in a corner and follows you to every workspace
hl.window_rule({
    name  = "picture-in-picture",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true, pin = true, keep_aspect_ratio = true,
    size  = "monitor_w*0.28 monitor_h*0.28", move = "monitor_w*0.70 monitor_h*0.68",
})

-- Windows that only ask something float in the middle instead of splitting your work
hl.window_rule({
    name  = "dialogs",
    match = { class = "^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|nm-connection-editor|blueman-manager|qt[56]ct|org\\.kde\\.polkit.*|zenity)$" },
    float = true, center = true,
})

-- A game is only the game: a thin border, and no round corners, shadow, blur or dimming. Most games do not say that they are one,
-- so Steam, gamescope, Minecraft and Windows programs (Lutris, Heroic, Wine) go by their class
for name, match in pairs({
    ["game-plain"]       = { content = "game" },
    ["game-plain-class"] = { class = "^(steam_app_.*|gamescope|[Mm]inecraft.*|.*\\.exe)$" },
}) do
    hl.window_rule({ name = name, match = match, border_size = 1, rounding = 0, no_shadow = true, no_blur = true, no_dim = true })
end

-- The mouse stays inside a game that fills the screen
hl.window_rule({
    name  = "game-mouse",
    match = { content = "game", fullscreen = true },
    confine_pointer = true,
})

-- Shows windows to X11 programs that share the screen (Zoom, old Discord); never seen itself
hl.window_rule({
    name  = "xwayland-video-bridge",
    match = { class = "xwaylandvideobridge" },
    no_initial_focus = true, no_focus = true, no_anim = true, no_blur = true, max_size = { 1, 1 }, opacity = 0.0,
})

-- Layer rules also return a handle.
-- layar beku untuk screenshot muncul seketika, tanpa animasi
hl.layer_rule({
    name    = "screenshot-beku",
    match   = { namespace = "^ararya-screenshot$" },
    no_anim = true,
})

-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})


---------------------------
---- TAMBAHAN LAPTOP   ----
---------------------------

hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY PATH XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE QT_PLUGIN_PATH QT_QPA_PLATFORMTHEME XCURSOR_SIZE XCURSOR_THEME; systemctl --user try-restart xdg-desktop-portal-hyprland xdg-desktop-portal")
    hl.exec_cmd("command -v qs >/dev/null || systemctl --user start hyprpolkitagent")   -- the shell asks for passwords itself; two at once get in each other's way
    hl.exec_cmd("if command -v qs >/dev/null; then ~/.config/quickshell/scripts/run.sh; else waybar; fi") -- starts the shell again if it dies
    -- notifikasi ditangani Ararya Shell; untuk kembali ke mako: hl.exec_cmd("mako")
    hl.exec_cmd("cd ~/.config/hypr && { [ -e idle-data.conf ] || : > idle-data.conf; }; exec hypridle")
    -- Wi-Fi and Bluetooth are in the shell, so their tray programs only run when there is no shell
    hl.exec_cmd("command -v qs >/dev/null || { nm-applet --indicator & blueman-applet; }")
end)

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Apps: Terminal" })
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser), { description = "Apps: Browser" })
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle"), { description = "Workspaces: Overview" })
-- Alt + Tab: the next window on this workspace, left to right, brought to the front
local function cycle(step)
    return function()
        local now = hl.get_active_window()
        local ws = now and now.workspace or hl.get_active_workspace()
        if not ws then return end
        local list = {}
        for _, w in ipairs(hl.get_workspace_windows(ws)) do if w.mapped and not w.hidden then list[#list + 1] = w end end
        if #list == 0 then return end
        table.sort(list, function(a, b)
            if a.at.x ~= b.at.x then return a.at.x < b.at.x end
            if a.at.y ~= b.at.y then return a.at.y < b.at.y end
            return a.address < b.address
        end)
        local at = step > 0 and 0 or 1
        for i, w in ipairs(list) do if now and w.address == now.address then at = i end end
        local to = list[(at - 1 + step) % #list + 1]
        hl.dispatch(hl.dsp.focus({ window = "address:" .. to.address }))
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
        if #list > 1 then hl.exec_cmd("qs ipc call switcher flash") end
    end
end
hl.bind("ALT + Tab",         cycle(1), { repeating = true, description = "Windows: Next window" })
hl.bind("ALT + SHIFT + Tab", cycle(-1), { repeating = true, description = "Windows: Previous window" })
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"), { description = "Apps: Choose wallpaper" })
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("qs ipc call dashboard toggle"), { description = "Apps: Dashboard" })
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("qs ipc call settings toggle"), { description = "Apps: Ararya Shell Settings" })
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("qs ipc call displays toggle"), { description = "System: Displays" })
hl.bind(mainMod .. " + X", hl.dsp.exec_cmd("qs ipc call session toggle"), { description = "System: Session menu" })
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("qs ipc call cheatsheet toggle"), { description = "System: Shortcut list" })
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("pidof -q hypridle && loginctl lock-session || ~/.config/hypr/scripts/lock.sh"), { description = "System: Lock screen" })
hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh full"), { description = "System: Screenshot full screen" })
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh"), { description = "System: Screenshot area" })
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("qs ipc call screenshot record"), { description = "System: Record the screen, or stop" })
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("qs ipc call screenshot draw"), { description = "System: Screenshot and draw on it" })
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("qs ipc call screenshot text"), { description = "System: Copy text from the screen" })
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("qs ipc call screenshot color"), { description = "System: Pick a color" })
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd("qs ipc call arcade toggle"), { description = "Apps: Arcade: focus, stages, score" })
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"), { description = "Apps: Clipboard history" })
hl.bind(mainMod .. " + period", hl.dsp.exec_cmd("qs ipc call launcher emoji"), { description = "Apps: Emoji" })
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("qs ipc call notifs toggle"), { description = "Apps: Notification center" })
hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd("qs ipc call quick toggle"), { description = "System: Quick settings" })
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("qs ipc call night toggle"), { description = "System: Night light" })
hl.bind(mainMod .. " + U", hl.dsp.exec_cmd("qs ipc call updates toggle"), { description = "Apps: Ararya Updates" })
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("qs ipc call monitor toggle"), { description = "Apps: Ararya Monitor" })
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("qs ipc call hub toggle"), { description = "Apps: Ararya Hub, all Ararya apps" })
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("qs ipc call theme toggle"), { description = "System: Themes" })
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd("qs ipc call fonts toggle"), { description = "Apps: Ararya Fonts" })
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd("qs ipc call assist toggle"), { description = "Apps: Ararya Assistant, finds what is wrong" })
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("qs ipc call dev toggle"), { description = "Apps: Ararya Dev" })
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("qs ipc call emulator toggle"), { description = "Apps: Ararya Emulator" })
hl.bind(mainMod .. " + SHIFT + U", hl.dsp.exec_cmd("qs ipc call store toggle"), { description = "Apps: Ararya Store, find and install apps" })
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd("qs ipc call game toggle"), { description = "Apps: Ararya Game" })
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh salin"), { description = "System: Screenshot area to clipboard" })

-- These animate themselves
for _, name in ipairs({ "ararya-overview", "ararya-switcher", "ararya-auth", "ararya-screenshot", "quickshell-cheatsheet" }) do
    hl.layer_rule({ match = { namespace = "^" .. name .. "$" }, no_anim = true })
end

-- Warna border dari matugen (dilewati kalau file-nya belum ada)
pcall(require, "colors")

-- Settings from Ararya Shell > Hyprland win over everything above; keep this last
pcall(function() require("gui").finish() end)
