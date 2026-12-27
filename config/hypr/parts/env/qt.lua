-- Qt apps: the style and the colors of the shell
hl.env("QT_PLUGIN_PATH", os.getenv("HOME") .. "/.local/lib/qt6/plugins") -- the "Ararya" Qt style
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct") -- known to both qt5ct and qt6ct
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
