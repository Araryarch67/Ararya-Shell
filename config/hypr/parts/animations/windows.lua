-- Windows that open, close and move
hl.animation({ leaf = "windows",          enabled = true, speed = 5,   spring = "glide" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 5,   spring = "land",  style = "popin 72%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.4, bezier = "leave", style = "popin 78%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 5,   spring = "glide" })
