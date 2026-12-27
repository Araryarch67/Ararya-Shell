-- The layout this computer was installed with
local kb = require("keyboard")
hl.config({
    input = {
        kb_layout  = kb.layout,
        kb_variant = kb.variant,
        kb_model   = kb.model,
        kb_options = kb.options,
        kb_rules   = "",
    },
})
