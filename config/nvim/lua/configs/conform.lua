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


-- Other languages, with the tools that are installed. These formats are the custom of the language, so they run on save
by_ft.python = { "ruff_organize_imports", "ruff_format" }
by_ft.go = { "goimports", "gofmt", stop_after_first = true }
by_ft.rust, by_ft.dart = { "rustfmt" }, { "dart_format" }
by_ft.c, by_ft.cpp = { "clang-format" }, { "clang-format" }
on_save.go, on_save.rust, on_save.dart = true, true, true
by_ft.php = { "pint" }

-- only when the project has said how it wants its code
local asks = { python = { "ruff.toml", ".ruff.toml" }, php = { "vendor/bin/pint" } }

return {
  formatters_by_ft = by_ft,
  default_format_opts = { lsp_format = "fallback" },
  format_on_save = function(bufnr)
    local ft = vim.bo[bufnr].filetype
    local wanted = on_save[ft] or asks[ft] and vim.fs.root(bufnr, function(name, dir)
      return vim.iter(asks[ft]):any(function(f)
        return f:find "/" and vim.uv.fs_stat(dir .. "/" .. f) ~= nil or name == f
      end)
    end)
    if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat or not wanted then
      return
    end
    if vim.api.nvim_buf_get_name(bufnr):find("/node_modules/", 1, true) then
      return
    end
    return { timeout_ms = 2000, lsp_format = "fallback" }
  end,
}
