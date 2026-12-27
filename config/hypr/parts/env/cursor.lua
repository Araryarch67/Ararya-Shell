-- The mouse cursor, from Ararya Shell Settings > Appearance. The theme itself is "default" in ~/.local/share/icons
local hasCursor, mouse = pcall(require, "cursor-data")
local mouseSize = tostring(hasCursor and type(mouse) == "table" and mouse.size or 24)
hl.env("XCURSOR_SIZE", mouseSize)
hl.env("HYPRCURSOR_SIZE", mouseSize)
