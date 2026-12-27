-- A game is only the game: a thin border, and no round corners, shadow, blur or dimming. Most games do not say that they are one,
-- so Steam, gamescope, Minecraft and Windows programs (Lutris, Heroic, Wine) go by their class
for name, match in pairs({
    ["game-plain"]       = { content = "game" },
    ["game-plain-class"] = { class = "^(steam_app_.*|gamescope|[Mm]inecraft.*|.*\\.exe)$" },
}) do
    hl.window_rule({ name = name, match = match, border_size = 1, rounding = 0, no_shadow = true, no_blur = true, no_dim = true })
end

-- The mouse stays inside a game that fills the screen
hl.window_rule({
    name  = "game-mouse",
    match = { content = "game", fullscreen = true },
    confine_pointer = true,
})
