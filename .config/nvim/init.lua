require("config.options")
require("config.clipboard").setup()
require("config.keymaps")

-- vim.pack can install missing plugins on its very first call. Only enter
-- the package manager during normal startup when the locked set is present.
if require("config.packages").load() then
  require("plugins.which-key")
  require("plugins.fzf-lua")
  require("plugins.oil")
  require("plugins.gitsigns")
  require("plugins.lualine")
  require("config.treesitter").setup()
  require("config.lsp").setup()
end
