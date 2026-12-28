-- What starts with Hyprland, in this order. https://wiki.hypr.land/configuring/core/autostart/
-- Ararya Shell Settings > Startup lists these commands: keep each on one line, inside hl.on("hyprland.start", ...)
require("load").all("parts.autostart", {
    "session",
    "sound",
    "passwords",
    "shell",
    "idle",
    "tray",
})
