-- Curves and springs by name

-- Of Hyprland
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

-- Ararya Shell motion: springs for what moves, soft curves for what fades
hl.curve("land",    { type = "spring", mass = 1, stiffness = 210, damping = 23 })              -- opens with a slight settle
hl.curve("glide",   { type = "spring", mass = 1, stiffness = 190, damping = 27 })              -- moves and resizes, no bounce
hl.curve("leave",   { type = "bezier", points = { {0.3, 0},    {0.8, 0.15} } })                -- gathers speed on the way out
hl.curve("soft",    { type = "bezier", points = { {0.2, 0},    {0, 1}      } })                -- Material 3 "standard"
hl.curve("sweep",   { type = "bezier", points = { {0.3, 0},    {0.1, 1}    } })                -- same feel as the wallpaper reveal
