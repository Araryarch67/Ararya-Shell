.pragma library
// What Hyprland accepts besides plain options, from wiki.hypr.land for 0.57.
// Field: [key, type, note, choices]

const pick = (...names) => names.map(n => ({ name: n === "" ? "Default" : n, value: n }));
const nums = o => Object.entries(o).map(([name, value]) => ({ name, value }));
const curveStyles = ["slide", "slidevert", "fade", "slidefade", "slidefadevert"];

const match = [
    ["class", "string", "App class, as a regular expression. Example: ^(firefox)$"],
    ["title", "string", "Window title, as a regular expression"],
    ["initial_class", "string", "Class the window opened with"],
    ["initial_title", "string", "Title the window opened with"],
    ["float", "bool", "Floating windows"],
    ["fullscreen", "bool", "Fullscreen windows"],
    ["focus", "bool", "The focused window"],
    ["pin", "bool", "Pinned windows"],
    ["group", "bool", "Grouped windows"],
    ["modal", "bool", "Pop-ups that block their parent window"],
    ["xwayland", "bool", "X11 windows"],
    ["workspace", "string", "Workspace, such as 3, name:web or special:magic"],
    ["tag", "string", "Windows with this tag"],
    ["xdg_tag", "string", "XDG tag, as a regular expression"],
    ["content", "string", "Kind of content", pick("none", "photo", "video", "game")],
    ["fullscreen_state_internal", "enum", "State Hyprland keeps", nums({ None: 0, Maximized: 1, Fullscreen: 2, Both: 3 })],
    ["fullscreen_state_client", "enum", "State the app was told", nums({ None: 0, Maximized: 1, Fullscreen: 2, Both: 3 })]
];
const opening = [
    ["float", "bool", "Open floating"],
    ["tile", "bool", "Open tiled"],
    ["center", "bool", "Center on the screen, floating only"],
    ["size", "string", "Width and height, such as 800 600 or monitor_w*0.5 monitor_h*0.5"],
    ["move", "string", "Position, such as 20 monitor_h-120"],
    ["workspace", "string", "Open on this workspace. Add \" silent\" to stay where you are"],
    ["monitor", "string", "Open on this monitor, such as eDP-1"],
    ["fullscreen", "bool", "Open fullscreen"],
    ["maximize", "bool", "Open maximized"],
    ["fullscreen_state", "string", "Internal and client state, such as 1 2"],
    ["pin", "bool", "Show on every workspace, floating only"],
    ["pseudo", "bool", "Open pseudotiled"],
    ["group", "string", "Group behavior", pick("set", "set always", "new", "lock", "lock always", "barred", "deny", "invade", "override", "unset")],
    ["no_initial_focus", "bool", "Do not focus when it opens"],
    ["suppress_event", "string", "Ignore requests from the app, separated by spaces", pick("fullscreen", "maximize", "activate", "activatefocus", "fullscreenoutput", "x11configurerequest")],
    ["content", "string", "Kind of content", pick("none", "photo", "video", "game")],
    ["no_close_for", "int", "Milliseconds during which it cannot be closed"],
    ["scrolling_width", "float", "Column width in the scrolling layout"]
];
const looks = [
    ["opacity", "string", "One to three numbers: active, inactive, fullscreen. Example: 0.95 0.85"],
    ["rounding", "int", "Corner radius"],
    ["rounding_power", "float", "Corner shape, 2 is a circle"],
    ["border_size", "int", "Border thickness"],
    ["border_color", "gradient", "Border color"],
    ["animation", "string", "Animation style, such as popin 80%", pick("slide", "popin", "gnomed")],
    ["decorate", "bool", "Draw borders and shadows"],
    ["dim_around", "bool", "Dim everything around it"],
    ["opaque", "bool", "Ignore the global opacity"],
    ["force_rgbx", "bool", "Turn off the app's own transparency"],
    ["xray", "bool", "Blur shows only the wallpaper"],
    ["no_anim", "bool", "No animations"],
    ["no_blur", "bool", "No blur"],
    ["no_dim", "bool", "Never dim"],
    ["no_shadow", "bool", "No shadow"],
    ["no_glow", "bool", "No glow"],
    ["no_wobble", "bool", "No wobble"],
    ["nearest_neighbor", "bool", "Sharp pixels when scaled"]
];
const acting = [
    ["no_focus", "bool", "Can never be focused"],
    ["no_follow_mouse", "bool", "Do not focus on hover"],
    ["stay_focused", "bool", "Keep focus while visible"],
    ["focus_on_activate", "bool", "Focus when the app asks"],
    ["allows_input", "bool", "Force an X11 window to receive input"],
    ["confine_pointer", "bool", "Keep the mouse inside"],
    ["idle_inhibit", "string", "Keep the screen on", pick("none", "always", "focus", "fullscreen")],
    ["min_size", "string", "Smallest size, such as 300 200"],
    ["max_size", "string", "Largest size, such as 1200 800"],
    ["no_max_size", "bool", "Ignore the app's size limit"],
    ["keep_aspect_ratio", "bool", "Keep proportions when resized"],
    ["persistent_size", "bool", "Remember the size"],
    ["no_shortcuts_inhibit", "bool", "Never let the app take shortcuts"],
    ["no_xdg_drags", "bool", "Block dragging by its own title bar"],
    ["scroll_mouse", "float", "Mouse scroll speed"],
    ["scroll_touchpad", "float", "Touchpad scroll speed"],
    ["sync_fullscreen", "bool", "Keep Hyprland and the app in the same state"],
    ["tag", "string", "Add with +name, remove with -name"],
    ["immediate", "bool", "Allow tearing, for games"],
    ["no_screen_share", "bool", "Hide from screen sharing"],
    ["render_unfocused", "bool", "Keep drawing in the background"],
    ["no_vrr", "bool", "No variable refresh rate"],
    ["no_auto_hdr", "bool", "No automatic HDR"],
    ["tonemap", "string", "HDR tone mapping", pick("on", "off", "clamp", "limited")]
];

const device = [
    ["enabled", "bool", "Use this device"],
    ["keybinds", "bool", "Shortcuts work from this device"],
    ["tags", "string", "Names for per-device shortcuts, separated by commas"],
    ["sensitivity", "float", "Pointer speed, -1 to 1"],
    ["accel_profile", "string", "Acceleration", pick("adaptive", "flat")],
    ["natural_scroll", "bool", "Reverse the scroll direction"],
    ["scroll_factor", "float", "Scroll speed"],
    ["scroll_method", "string", "Scroll method", pick("2fg", "edge", "on_button_down", "no_scroll")],
    ["scroll_button", "int", "Scroll button"],
    ["scroll_button_lock", "bool", "Scroll button stays on after a click"],
    ["scroll_points", "string", "Custom scroll acceleration"],
    ["left_handed", "bool", "Swap the left and right button"],
    ["rotation", "int", "Rotation in degrees"],
    ["middle_button_emulation", "bool", "Left and right together click the middle button"],
    ["disable_while_typing", "bool", "Touchpad pauses while typing"],
    ["tap_to_click", "bool", "Tap the touchpad to click"],
    ["tap_button_map", "string", "Buttons for 1, 2 and 3 fingers", pick("lrm", "lmr")],
    ["clickfinger_behavior", "bool", "Fingers on the pad choose the button"],
    ["tap_and_drag", "bool", "Tap, then drag"],
    ["drag_lock", "enum", "Lifting the finger keeps the drag", nums({ Off: 0, "With timeout": 1, Sticky: 2 })],
    ["drag_3fg", "enum", "Drag with more fingers", nums({ Off: 0, "3 fingers": 1, "4 fingers": 2 })],
    ["flip_x", "bool", "Reverse left and right"],
    ["flip_y", "bool", "Reverse up and down"],
    ["kb_layout", "string", "Keyboard layout, such as us"],
    ["kb_variant", "string", "Layout variant"],
    ["kb_options", "string", "XKB options, such as caps:escape"],
    ["kb_model", "string", "Keyboard model"],
    ["kb_rules", "string", "XKB rules"],
    ["kb_file", "string", "XKB file"],
    ["numlock_by_default", "bool", "Num Lock on at start"],
    ["repeat_rate", "int", "Repeats per second"],
    ["repeat_delay", "int", "Milliseconds before repeating"],
    ["resolve_binds_by_sym", "bool", "Shortcuts follow the device layout"],
    ["output", "string", "Monitor for a tablet or touchscreen"],
    ["transform", "int", "Rotate touch or tablet input, 0 to 7"],
    ["relative_input", "bool", "Tablet moves like a mouse"],
    ["region_position", "vec", "Tablet area position on the monitor"],
    ["region_size", "vec", "Tablet area size on the monitor"],
    ["absolute_region_position", "bool", "Position counts from the whole layout"],
    ["active_area_position", "vec", "Active area position in mm"],
    ["active_area_size", "vec", "Active area size in mm"],
    ["share_states", "enum", "Share key states, virtual keyboards", nums({ Off: 0, On: 1, "Except input methods": 2 })],
    ["release_pressed_on_close", "bool", "Release keys when a virtual keyboard closes"]
];

const kinds = {
    window_rules: {
        name: "Window rules", one: "window rule", icon: "select_window", note: "How apps open, look and behave", call: "hl.window_rule",
        base: { match: { class: "" } },
        groups: [
            { title: "Applies to", at: "match", fields: match },
            { title: "Name", fields: [["name", "string", "Optional name for this rule"]] },
            { title: "When it opens", fields: opening },
            { title: "Look", fields: looks },
            { title: "Behavior", fields: acting }
        ]
    },
    layer_rules: {
        name: "Layer rules", one: "layer rule", icon: "layers", note: "Bars, launchers, wallpapers and other shell parts", call: "hl.layer_rule",
        base: { match: { namespace: "" } },
        groups: [
            { title: "Applies to", at: "match", fields: [["namespace", "string", "Layer name, as a regular expression. hyprctl layers lists them"]] },
            { title: "Name", fields: [["name", "string", "Optional name for this rule"]] },
            { title: "Effects", fields: [
                ["blur", "bool", "Blur behind it"], ["blur_popups", "bool", "Blur behind its pop-ups"], ["ignore_alpha", "float", "No blur where opacity is below this, 0 to 1"],
                ["xray", "bool", "Blur shows only the wallpaper"], ["dim_around", "bool", "Dim everything behind it"], ["no_anim", "bool", "No animations"],
                ["animation", "string", "Animation style", pick("slide", "popin", "fade")], ["order", "int", "Who gets screen space first, higher wins"],
                ["above_lock", "enum", "Show above the lock screen", nums({ No: 0, Yes: 1, "Yes, and clickable": 2 })], ["no_screen_share", "bool", "Hide from screen sharing"]] }
        ]
    },
    workspace_rules: {
        name: "Workspace rules", one: "workspace rule", icon: "grid_view", note: "Monitor, layout and gaps for each workspace", call: "hl.workspace_rule",
        base: { workspace: "" },
        groups: [{ title: "Workspace", fields: [["workspace", "string", "Number, name:web, special:magic, or a selector such as w[tv1]"]] },
            { title: "Settings", fields: [
                ["monitor", "string", "Keep it on this monitor"], ["default", "bool", "First workspace on that monitor"], ["persistent", "bool", "Keep it even when empty"],
                ["default_name", "string", "Name shown for it"], ["layout", "string", "Layout", pick("dwindle", "master", "scrolling", "monocle")], ["layout_opts", "map", "Layout options, such as orientation=top, direction=down"],
                ["gaps_in", "gaps", "Gaps between windows"], ["gaps_out", "gaps", "Gaps to the screen edge"], ["float_gaps", "gaps", "Gaps for floating windows"],
                ["border_size", "int", "Border thickness"], ["no_border", "bool", "No borders"], ["no_rounding", "bool", "Square corners"], ["no_shadow", "bool", "No shadows"], ["decorate", "bool", "Draw borders and shadows"],
                ["animation", "string", "Animation style", pick(...curveStyles)], ["on_created_empty", "string", "Command to run when it opens empty"]] }]
    },
    binds: {
        name: "Custom shortcuts", one: "shortcut", icon: "keyboard_command_key", note: "New keys for any command or Hyprland action",
        base: { keys: "", command: "" },
        groups: [{ title: "Shortcut", fields: [
            ["keys", "string", "Such as SUPER + T, CTRL + ALT + F5 or SUPER + mouse:274"],
            ["command", "string", "Command to run, such as firefox"],
            ["action", "string", "Or a Hyprland action instead of a command", [
                ["Close window", "hl.dsp.window.close()"], ["Force close", "hl.dsp.window.kill()"], ["Toggle floating", "hl.dsp.window.float()"], ["Fullscreen", 'hl.dsp.window.fullscreen({ mode = "fullscreen" })'],
                ["Maximize", 'hl.dsp.window.fullscreen({ mode = "maximized" })'], ["Pin", "hl.dsp.window.pin()"], ["Center", "hl.dsp.window.center()"], ["Pseudotile", "hl.dsp.window.pseudo()"],
                ["Next window", "hl.dsp.window.cycle_next()"], ["Last window", "hl.dsp.focus({ last = true })"], ["Move window left", 'hl.dsp.window.move({ direction = "left" })'], ["Swap left", 'hl.dsp.window.swap({ direction = "left" })'],
                ["Resize wider", "hl.dsp.window.resize({ x = 50, y = 0, relative = true })"], ["Next monitor", 'hl.dsp.focus({ monitor = "+1" })'], ["Window to next monitor", 'hl.dsp.window.move({ monitor = "+1" })'],
                ["Next workspace", 'hl.dsp.focus({ workspace = "e+1" })'], ["Scratchpad", 'hl.dsp.workspace.toggle_special("magic")'], ["Toggle group", "hl.dsp.group.toggle()"], ["Next in group", "hl.dsp.group.next()"],
                ["Lock group", "hl.dsp.group.lock()"], ["Layout message", 'hl.dsp.layout("togglesplit")'], ["Pass to app", 'hl.dsp.pass({ window = "class:^(discord)$" })'], ["Reload config", "hl.dsp.reload_config()"]
            ].map(([name, value]) => ({ name, value }))],
            ["description", "string", "Name shown in the shortcut list"]] },
            { title: "Behavior", fields: [
                ["repeating", "bool", "Repeat while held"], ["locked", "bool", "Works on the lock screen"], ["release", "bool", "Run when the key is released"], ["long_press", "bool", "Run on a long press"],
                ["non_consuming", "bool", "The app gets the keys too"], ["auto_consuming", "bool", "The app gets the keys if the action fails"], ["transparent", "bool", "Other shortcuts cannot hide it"], ["ignore_mods", "bool", "Ignore Super, Ctrl, Alt and Shift"],
                ["dont_inhibit", "bool", "Works even if an app takes all shortcuts"], ["mouse", "bool", "Mouse shortcut for dragging"], ["click", "bool", "Only on a click without moving"], ["drag", "bool", "Only when the mouse moves"],
                ["submap_universal", "bool", "Works in every submap"], ["allow_input_capture", "bool", "Works while input is captured"]] }]
    },
    gestures: {
        name: "Touchpad gestures", one: "gesture", icon: "swipe", note: "Swipes and pinches", call: "hl.gesture",
        base: { fingers: 3, direction: "up", action: "fullscreen" },
        groups: [{ title: "Gesture", fields: [
            ["fingers", "enum", "Number of fingers", [2, 3, 4, 5].map(n => ({ name: String(n), value: n }))],
            ["direction", "choice", "Movement", pick("horizontal", "vertical", "left", "right", "up", "down", "swipe", "pinch", "pinchin", "pinchout")],
            ["action", "choice", "What it does", pick("workspace", "move", "resize", "special", "close", "fullscreen", "float", "cursor_zoom", "scroll_move", "unset")]] },
            { title: "Details", fields: [
                ["mods", "string", "Keys to hold, such as SUPER or ALT SHIFT"], ["scale", "float", "Speed, 0.1 to 10"], ["workspace_name", "string", "Scratchpad name, for the special action"],
                ["mode", "string", "Variant of the action", pick("maximize", "float", "tile", "mult", "live")], ["zoom_level", "float", "Zoom, for cursor_zoom"], ["disable_inhibit", "bool", "Works even if an app takes all shortcuts"]] }]
    },
    devices: {
        name: "Devices", one: "device", icon: "mouse", note: "Settings for one mouse, touchpad or keyboard", call: "hl.device",
        base: { name: "" },
        groups: [{ title: "Device", fields: [["name", "string", "Pick a connected device or type its name", "devices"]] }, { title: "Settings", fields: device }]
    },
    env: {
        name: "Environment", one: "variable", icon: "data_object", note: "Variables for every app", later: "Applies after you log in again.",
        base: { name: "", value: "" },
        groups: [{ title: "Variable", fields: [["name", "string", "Such as QT_QPA_PLATFORM", pick("XCURSOR_THEME", "XCURSOR_SIZE", "HYPRCURSOR_THEME", "HYPRCURSOR_SIZE", "GTK_THEME", "GDK_BACKEND", "QT_QPA_PLATFORM", "QT_QPA_PLATFORMTHEME", "QT_AUTO_SCREEN_SCALE_FACTOR", "QT_WAYLAND_DISABLE_WINDOWDECORATION", "SDL_VIDEODRIVER", "CLUTTER_BACKEND", "AQ_DRM_DEVICES", "AQ_NO_MODIFIERS", "AQ_FORCE_LINEAR_BLIT", "AQ_MGPU_NO_EXPLICIT", "AQ_NO_KMS_REQUIREMENT", "AQ_NO_ATOMIC", "AQ_TRACE", "HYPRLAND_TRACE", "HYPRLAND_NO_RT", "HYPRLAND_NO_SD_NOTIFY", "HYPRLAND_NO_SD_VARS")], ["value", "string", "Its value"]] }]
    },
    autostart: {
        name: "Startup apps", one: "command", icon: "rocket_launch", note: "Commands at login, reload or logout", later: "Runs the next time you log in.",
        base: { cmd: "", when: "start" },
        groups: [{ title: "Command", fields: [["cmd", "string", "Such as firefox"], ["when", "choice", "When to run it", [{ name: "At login", value: "start" }, { name: "On every config reload", value: "reload" }, { name: "At logout", value: "shutdown" }]]] }]
    },
    permissions: {
        name: "Permissions", one: "permission", icon: "shield", note: "Who may record the screen or add keyboards", call: "hl.permission", later: "Applies after you log in again, and only while \u201cEnforce permissions\u201d is on in System.",
        base: { binary: "", type: "screencopy", mode: "ask" },
        groups: [{ title: "Permission", fields: [["binary", "string", "Program path or device name, as a regular expression. Example: /usr/bin/grim"],
            ["type", "choice", "What it is about", pick("screencopy", "plugin", "keyboard", "cursorpos", "input-capture")], ["mode", "choice", "Answer", pick("allow", "ask", "deny")]] }]
    }
};

// extra monitor settings, shown on the Displays page
const monitor = [
    ["vrr", "enum", "Variable refresh rate", nums({ "Follow global": -1, Off: 0, On: 1, Fullscreen: 2, "Games and video": 3 })],
    ["bitdepth", "enum", "Color depth", nums({ "8 bit": 8, "10 bit": 10 })],
    ["cm", "choice", "Color preset", pick("auto", "srgb", "dcip3", "dp3", "adobe", "wide", "edid", "hdr", "hdredid")],
    ["sdr_eotf", "choice", "SDR brightness curve", pick("default", "gamma22", "srgb")],
    ["icc", "string", "Color profile, full path to an .icc or .icm file"],
    ["sdrbrightness", "float", "SDR brightness in HDR mode, 1 is normal"],
    ["sdrsaturation", "float", "SDR saturation in HDR mode, 1 is normal"],
    ["sdr_min_luminance", "float", "Darkest SDR level"], ["sdr_max_luminance", "int", "Brightest SDR level"],
    ["min_luminance", "float", "Darkest level the monitor can show"], ["max_luminance", "int", "Brightest level the monitor can show"], ["max_avg_luminance", "int", "Highest average brightness"],
    ["supports_wide_color", "enum", "Wide color", nums({ Off: -1, Auto: 0, On: 1 })], ["supports_hdr", "enum", "HDR", nums({ Off: -1, Auto: 0, On: 1 })],
    ["reserved_area", "gaps", "Empty space at the edges"]
];

// options, by category
const sections = [
    { id: "general", name: "General", icon: "tune", note: "Borders, gaps, layout, snapping", from: ["general"] },
    { id: "decoration", name: "Decoration", icon: "blur_on", note: "Corners, opacity, shadow, glow, blur, wobble", from: ["decoration"] },
    { id: "animations", name: "Animations", icon: "animation", note: "Speed, style and curves of every animation", from: ["animations"] },
    { id: "input", name: "Input", icon: "keyboard", note: "Keyboard, mouse, touchpad, tablet", from: ["input", "input-capture"] },
    { id: "swipe", name: "Swipe behavior", icon: "swipe_right", note: "How workspace swipes feel", from: ["gestures"] },
    { id: "shortcuts", name: "Shortcut behavior", icon: "keyboard_option_key", note: "How shortcuts and focus act", from: ["binds"] },
    { id: "group", name: "Groups", icon: "tab_group", note: "Tabbed windows and their bar", from: ["group"] },
    { id: "layouts", name: "Layouts", icon: "view_quilt", note: "Dwindle, master and scrolling", from: ["layout", "dwindle", "master", "scrolling"] },
    { id: "cursor", name: "Cursor", icon: "arrow_selector_tool", note: "Hiding, warping, zoom", from: ["cursor"] },
    { id: "misc", name: "Miscellaneous", icon: "more_horiz", note: "Wallpaper, VRR, focus, lock screen", from: ["misc", "layers"] },
    { id: "system", name: "System", icon: "memory", note: "X11, rendering, HDR, permissions, debugging", from: ["xwayland", "render", "opengl", "ecosystem", "quirks", "experimental", "debug"] }
];

const choices = {
    "general:layout": pick("dwindle", "master", "scrolling", "monocle"),
    "input:accel_profile": pick("", "adaptive", "flat"),
    "input:scroll_method": pick("", "2fg", "edge", "on_button_down", "no_scroll"),
    "input:touchpad:tap_button_map": pick("", "lrm", "lmr"),
    "master:new_status": pick("master", "slave", "inherit"),
    "master:new_on_active": pick("before", "after", "none"),
    "master:orientation": pick("left", "right", "top", "bottom", "center"),
    "master:center_master_fallback": pick("left", "right", "top", "bottom"),
    "scrolling:direction": pick("left", "right", "up", "down"),
    "render:cm_sdr_eotf": pick("default", "gamma22", "gamma22force", "srgb"),
    "misc:bell_sound": pick("default", "none"),
    "misc:force_default_wallpaper": nums({ Random: -1, Plain: 0, "Wallpaper 1": 1, "Wallpaper 2": 2 }),
    "input:touchpad:drag_lock": nums({ Off: 0, "With timeout": 1, Sticky: 2 }),
    "input:float_switch_override_focus": nums({ Off: 0, "Tiled to floating": 1, "Also floating to floating": 2 }),
    "misc:initial_workspace_tracking": nums({ Off: 0, Once: 1, "Child windows too": 2 }),
    "misc:new_float_force_onscreen": nums({ Off: 0, Partly: 1, Fully: 2 }),
    "misc:float_force_onscreen": nums({ Off: 0, Partly: 1, Fully: 2 }),
    "binds:workspace_center_on": nums({ Workspace: 0, "Last window": 1 }),
    "binds:focus_preferred_method": nums({ "Last used": 0, "Longest shared edge": 1 }),
    "scrolling:follow_focus": nums({ Never: 0, "When needed": 1, Always: 2 })
};

// tried out for a few seconds first, because they can leave the screen unusable
const risky = /^(render|opengl|debug|quirks|experimental):|^decoration:screen_shader$|^cursor:(invisible|no_hardware_cursors|use_cpu_buffer|zoom_factor)$|^misc:vrr$|^input:(kb_|touchpad:|sensitivity|scroll_method|rotation|left_handed)/;
const never = { "debug:manual_crash": "Crashes Hyprland on purpose, so it is not offered here." };

const words = { kb: "Keyboard", vrr: "VRR", dpms: "screen wake-up", hdr: "HDR", fps: "FPS", cm: "Color management", fp16: "FP16", anr: "\u201cNot responding\u201d", vfr: "VFR", gl: "GL", ds: "Direct scanout", icc: "ICC", vcgt: "VCGT", fs: "fullscreen", rmb: "RMB", xdg: "XDG", ctm: "CTM", sdr: "SDR", eotf: "curve", tf: "curve", aa: "anti-aliasing", cpu: "CPU", mfact: "Master size", col: "", dnd: "drag and drop", vk: "virtual keyboards", "8b": "8 bit", wo: "without", 3: "3", "3fg": "with 3 or 4 fingers", swapcol: "column swap", xwayland: "XWayland", nvidia: "NVIDIA", hyprland: "Hyprland", hyprcursor: "Hyprcursor", gsettings: "GSettings" };
function title(name) {
    const last = name.split(":").pop().replace(/^col\./, "");
    const t = last.split(/[_\-.]/).map(w => words[w] ?? w).filter(w => w).join(" ");
    return t[0].toUpperCase() + t.slice(1);
}
const heads = { general: "General", decoration: "Windows", animations: "General", input: "Keyboard and mouse", "input-capture": "Input capture", gestures: "Workspace swipe", binds: "Shortcuts", group: "Groups", layout: "All layouts", dwindle: "Dwindle", master: "Master", scrolling: "Scrolling", cursor: "Cursor", misc: "General", layers: "Layers", xwayland: "X11 apps", render: "Rendering", opengl: "OpenGL", ecosystem: "Hyprland", quirks: "Workarounds", experimental: "Experimental", debug: "Debugging",
    touchdevice: "Touchscreen", virtualkeyboard: "Virtual keyboard", tablettool: "Tablet pen", groupbar: "Group bar", motion_blur: "Motion blur", heat_shimmer: "heat shimmer", fluid_jar: "fluid jar" };
function head(name) {
    const p = name.split(":").slice(0, -1);
    if (p.length === 1) return heads[p[0]] ?? p[0];
    const t = p.slice(1).map(w => heads[w] ?? w).join(", ");
    return t[0].toUpperCase() + t.slice(1);
}
