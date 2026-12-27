-- The line around a window
hl.config({
    general = {
        border_size = 4,
        col = {
            active_border   = "rgba(33ccffff)", -- until matugen has written colors.lua
            inactive_border = "rgba(595959aa)",
        },
        resize_on_border = false, -- true: drag borders and gaps to resize
    },
})
