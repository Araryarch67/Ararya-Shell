-- The mouse
hl.config({
    input = {
        follow_mouse = 1, -- the window under the mouse is the one you type in
        sensitivity  = 0, -- -1.0 to 1.0, 0 changes nothing
    },
    -- a click with the wheel does not paste the text you selected last. The switch is in Settings > Date and system
    misc = { middle_click_paste = false },
})
