-- The file manager always floats in the middle, over what you are doing. Super+F puts one between the other windows
hl.window_rule({
    name  = "files",
    match = { class = "^(org\\.kde\\.)?dolphin$" },
    float = true, center = true,
})
-- its main window gets a good size; what it asks keeps its own
hl.window_rule({
    name  = "files-size",
    match = { class = "^(org\\.kde\\.)?dolphin$", initial_title = ".*Dolphin$" },
    size  = "monitor_w*0.62 monitor_h*0.70",
})
