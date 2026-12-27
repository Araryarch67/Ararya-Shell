require("nvchad.configs.lspconfig").defaults()

local ts = require "utils.ts"
local lsp = vim.lsp

-- Moving or renaming a file in the tree also fixes the imports
lsp.config("*", {
  capabilities = {
    workspace = { fileOperations = { didRename = true, willRename = true } },
  },
})

---------------------------------------------------------------- TypeScript
local inlay = {
  parameterNames = { enabled = "literals", suppressWhenArgumentMatchesName = true },
  parameterTypes = { enabled = true },
  variableTypes = { enabled = false },
  propertyDeclarationTypes = { enabled = true },
  functionLikeReturnTypes = { enabled = true },
  enumMemberValues = { enabled = true },
}

local vtsls_root = lsp.config.vtsls.root_dir
local lang = {
  inlayHints = inlay,
  updateImportsOnFileMove = { enabled = "always" },
  suggest = { completeFunctionCalls = true },
  preferences = { preferTypeOnlyAutoImports = true },
  tsserver = { maxTsServerMemory = 8192 },
}

lsp.config("vtsls", {
  filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact", "vue" },
  root_dir = function(bufnr, on_dir)
    if not ts.native_bin(bufnr) then
      vtsls_root(bufnr, on_dir)
    end
  end,
  settings = {
    typescript = lang,
    javascript = lang,
    vtsls = {
      experimental = { completion = { enableServerSideFuzzyMatch = true, entriesLimit = 200 } },
      tsserver = {
        globalPlugins = {
          {
            name = "@vue/typescript-plugin",
            location = vim.fn.stdpath "data"
              .. "/mason/packages/vue-language-server/node_modules/@vue/language-server",
            languages = { "vue" },
            configNamespace = "typescript",
          },
        },
      },
    },
  },
})

local native = {} ---@type table<string, string>
lsp.config("tsc", {
  settings = { ["js/ts"] = { inlayHints = inlay } },
  cmd = function(dispatchers, config)
    return lsp.rpc.start({ native[config.root_dir] or "tsc", "--lsp", "--stdio" }, dispatchers)
  end,
  root_dir = function(bufnr, on_dir)
    local bin = ts.native_bin(bufnr)
    if bin then
      vtsls_root(bufnr, function(root)
        native[root] = bin
        on_dir(root)
      end)
    end
  end,
})

---------------------------------------------------------------- Framework
local astro_init = lsp.config.astro.before_init
lsp.config("astro", {
  before_init = function(params, config)
    astro_init(params, config)
    local t = config.init_options.typescript
    if not t.tsdk or not vim.uv.fs_stat(t.tsdk .. "/tsserverlibrary.js") then
      t.tsdk = ts.bundled_tsdk() or t.tsdk
    end
  end,
})

-- only in projects that use Tailwind. It would run in every folder with git otherwise, also for a README
lsp.config("tailwindcss", {
  root_dir = function(bufnr, on_dir)
    local root = vim.fs.root(bufnr, function(name, dir)
      if name:match "^tailwind%.config%." then
        return true
      end
      if name ~= "package.json" and name ~= "deno.json" then
        return false
      end
      local ok, lines = pcall(vim.fn.readfile, dir .. "/" .. name)
      return ok and table.concat(lines, "\n"):find("tailwindcss", 1, true) ~= nil
    end)
    if root then
      on_dir(root)
    end
  end,
  settings = {
    tailwindCSS = {
      classFunctions = { "cva", "cx", "cn", "clsx", "tv", "twMerge" },
    },
  },
})

lsp.config("emmet_language_server", {
  filetypes = {
    "html", "css", "scss", "less", "javascriptreact", "typescriptreact", "vue", "svelte", "astro", "php", "blade",
  },
})

lsp.config("html", { filetypes = { "html", "blade" } })

-- only in projects with a GraphQL config
lsp.config("graphql", {
  root_dir = function(bufnr, on_dir)
    local root = vim.fs.root(bufnr, function(name)
      return name:match "^%.graphqlrc" or name:match "^graphql%.config%."
    end)
    if root then
      on_dir(root)
    end
  end,
})

---------------------------------------------------------------- CSS, JSON, YAML
local css = { validate = true, lint = { unknownAtRules = "ignore" } } -- @apply, @theme and so on
lsp.config("cssls", { settings = { css = css, scss = css, less = css } })

lsp.config("jsonls", {
  settings = { json = { schemas = require("schemastore").json.schemas(), validate = { enable = true } } },
})

lsp.config("yamlls", {
  settings = {
    redhat = { telemetry = { enabled = false } },
    yaml = {
      schemaStore = { enable = false, url = "" },
      schemas = require("schemastore").yaml.schemas(),
    },
  },
})

lsp.enable {
  "html", "cssls", "tailwindcss", "emmet_language_server",
  "vtsls", "tsc", "eslint", "biome",
  "vue_ls", "svelte", "astro", "mdx_analyzer",
  "jsonls", "yamlls", "graphql", "prismals",
  "dockerls", "docker_compose_language_service",
  "bashls", "marksman", "intelephense",
}

-- rustup puts a rust-analyzer in the path that only says it is not installed
local function there(bin)
  local path = vim.fn.exepath(bin)
  if path == "" or vim.fs.basename(vim.uv.fs_realpath(path) or path) ~= "rustup" then
    return path ~= ""
  end
  return vim.fn.glob("~/.rustup/toolchains/*/bin/" .. bin) ~= ""
end

-- other languages, only when their server is installed on the system
for name, bin in pairs {
  basedpyright = "basedpyright-langserver", gopls = "gopls", rust_analyzer = "rust-analyzer",
  clangd = "clangd", dartls = "dart", qmlls = "qmlls6", zls = "zls",
} do
  if there(bin) then
    if name == "qmlls" then
      lsp.config("qmlls", { cmd = { bin } })
    end
    lsp.enable(name)
  end
end

vim.diagnostic.config {
  severity_sort = true,
  virtual_text = false, -- tiny-inline-diagnostic shows them
  float = { border = "rounded", source = true },
}
