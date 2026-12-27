-- The small video of a browser floats in a corner and follows you to every workspace
hl.window_rule({
    name  = "picture-in-picture",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true, pin = true, keep_aspect_ratio = true,
    size  = "monitor_w*0.28 monitor_h*0.28", move = "monitor_w*0.70 monitor_h*0.68",
})
