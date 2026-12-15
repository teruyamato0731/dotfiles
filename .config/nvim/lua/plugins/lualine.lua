require("lualine").setup({
  options = {
    icons_enabled = false,
    theme = "monokai-pro",
    component_separators = { left = "|", right = "|" },
    section_separators = "",
    globalstatus = true,
  },
  sections = {
    lualine_a = { "mode" },
    lualine_b = {
      "branch",
      { "diff", symbols = { added = "+", modified = "~", removed = "-" } },
      { "diagnostics", symbols = { error = "E:", warn = "W:", info = "I:", hint = "H:" } },
    },
    lualine_c = { { "filename", path = 1 } },
    lualine_x = { "encoding", "fileformat", "filetype" },
    lualine_y = { "progress" },
    lualine_z = { "location" },
  },
})

-- The mode is displayed by lualine. Leave the stock statusline and
-- showmode intact when packages are unavailable.
vim.opt.showmode = false
