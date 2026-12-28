-- The mouse
hl.config({
    input = {
        follow_mouse = 1, -- the window under the mouse is the one you type in
        sensitivity  = 0, -- -1.0 to 1.0, 0 changes nothing
    },
})

-- A click with the wheel does not paste the text you selected last, unless you turn that on in Settings > Date and system.
-- Apps keep such text for themselves, so it is forgotten the moment you press. The click itself goes on to the app.
local found, wheel = pcall(require, "wheel-data")
if not (found and type(wheel) == "table" and wheel.paste) then
    hl.bind("mouse:274", hl.dsp.exec_cmd("wl-copy --primary --clear"), { non_consuming = true, ignore_mods = true, description = "Windows: Click without pasting" })
end
