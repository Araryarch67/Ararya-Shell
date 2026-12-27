-- The panels of the shell

-- The frozen picture of the screen appears at once
hl.layer_rule({
    name    = "screenshot-beku",
    match   = { namespace = "^ararya-screenshot$" },
    no_anim = true,
})

-- These animate themselves
for _, name in ipairs({ "ararya-overview", "ararya-switcher", "ararya-auth", "ararya-screenshot", "quickshell-cheatsheet" }) do
    hl.layer_rule({ match = { namespace = "^" .. name .. "$" }, no_anim = true })
end
