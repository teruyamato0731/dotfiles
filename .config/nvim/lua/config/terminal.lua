local M = {}

function M.open()
  local root = require("config.project").root()
  -- The split gets its own cwd; the file window and global cwd stay
  -- unchanged. Let :terminal use Nvim's existing shell configuration.
  vim.cmd("botright new")
  vim.cmd.lcd(vim.fn.fnameescape(root))
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

return M
