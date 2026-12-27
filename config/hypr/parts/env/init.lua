-- Environment of every app. https://wiki.hypr.land/configuring/core/environment-variables/
require("load").all("parts.env", {
    "cursor",
    "qt",
    "graphics",
    "wayland",
    "path",
})
