-- Web pages, and going on where you were
return {
  -- HTML, Markdown and SVG in the browser, following what you type
  { "brianhuster/live-preview.nvim", cmd = "LivePreview" },

  { "folke/persistence.nvim", event = "BufReadPre", opts = {} },
}
