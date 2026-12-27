-- How windows share the screen. https://wiki.hypr.land/configuring/layouts/dwindle-layout/ and the pages next to it
hl.config({
    general   = { layout = "dwindle" },
    dwindle   = { preserve_split = true },
    master    = { new_status = "master" },
    scrolling = { fullscreen_on_one_column = true },
})
