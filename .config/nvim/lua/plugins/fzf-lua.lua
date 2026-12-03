local fzf = require("fzf-lua")
local root = require("config.project").root
local map = vim.keymap.set

fzf.setup({
  defaults = {
    file_icons = false,
    git_icons = false,
    color_icons = false,
  },
  fzf_colors = true,
  winopts = {
    height = 0.85,
    width = 0.90,
    preview = { layout = "flex" },
  },
  files = {
    hidden = true,
    file_icons = false,
  },
  grep = {
    hidden = true,
    file_icons = false,
    rg_opts = [[--column --line-number --no-heading --color=always --smart-case --hidden -g "!.git" -g "!.jj" --max-columns=4096 -e]],
  },
  git = {
    status = {
      file_icons = false,
      -- Review changes here; use explicit Gitsigns commands or lazygit
      -- for index/worktree mutations. Disable the stock action shortcuts.
      actions = {
        ["left"] = false,
        ["right"] = false,
        ["ctrl-x"] = false,
      },
    },
  },
})

local function project_picker(picker)
  return function()
    picker({ cwd = root(), file_icons = false, git_icons = false })
  end
end

map("n", "<leader>ff", project_picker(fzf.files), { desc = "Find project files" })
map("n", "<leader>fg", project_picker(fzf.live_grep), { desc = "Search project text" })
map("n", "<leader>fb", fzf.buffers, { desc = "Find open buffers" })
map("n", "<leader>fr", fzf.oldfiles, { desc = "Find recent files" })
map("n", "<leader>fh", fzf.helptags, { desc = "Find help tags" })
map("n", "<leader>f.", fzf.resume, { desc = "Resume last picker" })
map("n", "<leader>gg", function()
  local dir = root()
  if not vim.fs.root(dir, ".git") then
    vim.notify("Not in a Git repository", vim.log.levels.WARN)
    return
  end
  fzf.git_status({ cwd = dir, file_icons = false })
end, { desc = "Git status" })

require("which-key").add({
  { "<leader>f", group = "Find" },
  { "<leader>g", group = "Git" },
})
