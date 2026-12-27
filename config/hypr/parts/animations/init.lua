-- How things move. https://wiki.hypr.land/configuring/core/animations/
require("load").all("parts.animations", {
    "curves",      -- the others use these, so first
    "base",        -- on or off, and what has no setting of its own
    "windows",
    "fades",
    "layers",
    "workspaces",
    "zoom",
})
