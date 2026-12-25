local biome_files = { "biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc" }

-- Projects with a biome.json use Biome, the others Prettier.
local function web(bufnr)
  if vim.fs.root(bufnr, biome_files) then
    return { "biome-check" }
  end
  return { "prettierd", "prettier", stop_after_first = true }
end
local prettier = { "prettierd", "prettier", stop_after_first = true }

local by_ft = { lua = { "stylua" }, sh = { "shfmt" }, bash = { "shfmt" } }
local on_save = {}

for _, ft in ipairs {
  "javascript", "javascriptreact", "typescript", "typescriptreact",
  "json", "jsonc", "css", "graphql", "html", "vue",
} do
  by_ft[ft], on_save[ft] = web, true
end
for _, ft in ipairs { "scss", "less", "markdown", "mdx", "yaml", "yaml.docker-compose" } do
  by_ft[ft], on_save[ft] = prettier, true
end
-- Their Prettier plugin belongs to the project; the language server always works
on_save.svelte, on_save.astro, on_save.prisma = true, true, true

return {
  formatters_by_ft = by_ft,
  default_format_opts = { lsp_format = "fallback" },
  format_on_save = function(bufnr)
    if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat or not on_save[vim.bo[bufnr].filetype] then
      return
    end
    if vim.api.nvim_buf_get_name(bufnr):find("/node_modules/", 1, true) then
      return
    end
    return { timeout_ms = 2000, lsp_format = "fallback" }
  end,
}
