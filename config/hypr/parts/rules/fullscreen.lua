-- A film or a game with a controller does not count as "nobody is here"
hl.window_rule({
    name  = "awake-in-fullscreen",
    match = { fullscreen = true },
    idle_inhibit = "fullscreen",
})
