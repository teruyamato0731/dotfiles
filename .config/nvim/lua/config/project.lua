local M = {}

-- Use the current file's repository (including worktrees with a .git file).
-- Special buffers and unnamed buffers fall back to the window's cwd.
function M.root()
  local cwd = vim.fn.getcwd()
  local buf = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(buf)
  local start = cwd
  if vim.bo[buf].buftype == "" and name ~= "" then
    start = vim.fs.dirname(name)
  end
  return vim.fs.root(start, ".git") or cwd
end

return M
