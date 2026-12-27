-- Rules for windows and for the layers of the shell. The last one that matches wins. https://wiki.hypr.land/configuring/core/rules/
require("load").all("parts.rules", {
    "maximize",
    "x11",
    "fullscreen",
    "video",
    "dialogs",
    "files",
    "games",
    "run",
    "shell",       -- the panels of the shell
})
