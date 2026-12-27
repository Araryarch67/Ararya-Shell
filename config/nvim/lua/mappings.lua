require "nvchad.mappings"

-- One file for each subject in lua/keys/. The first word of desc is the group in the cheatsheet (<leader>ch)
for _, subject in ipairs {
  "general", "code", "lists", "git", "test", "debug", "switches", "jump", "project",
} do
  require("keys." .. subject)
end

-- yours, after everything else
require("utils.custom").load()
