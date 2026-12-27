-- Screens. https://wiki.hypr.land/configuring/core/monitors/
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
pcall(require, "displays") -- display modes (SUPER + P) and what Ararya Shell Settings > Displays keeps
pcall(require, "x11")      -- X11 apps follow the scale of the screen in use
