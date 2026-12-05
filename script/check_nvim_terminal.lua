-- Test the real shell independently of terminal screen rendering.
-- The shell harness retains the fixture until Neovim exits.
vim.opt.runtimepath:prepend(assert(arg[1]))
local root = assert(arg[2])
vim.fn.mkdir(root .. "/.git", "p")
vim.fn.mkdir(root .. "/nested", "p")
local file = root .. "/nested/example.txt"
assert(vim.fn.writefile({ "example" }, file) == 0)
vim.cmd.edit(vim.fn.fnameescape(file))

local win = vim.api.nvim_get_current_win()
local buf = vim.api.nvim_get_current_buf()
local cwd = vim.fn.getcwd()
local global_cwd = vim.fn.getcwd(-1)
local scope = vim.fn.haslocaldir(win)
vim.o.shell = "/bin/sh"

require("config.terminal").open()
vim.cmd.stopinsert()
local terminal_win = vim.api.nvim_get_current_win()
assert(terminal_win ~= win and vim.bo.buftype == "terminal", "Expected terminal split")
assert(vim.fn.getcwd() == root, "Wrong terminal window cwd")
assert(vim.api.nvim_win_get_buf(win) == buf, "Original buffer changed")
assert(vim.fn.getcwd(win) == cwd and vim.fn.getcwd(-1) == global_cwd
  and vim.fn.haslocaldir(win) == scope, "Original directory scope changed")

vim.api.nvim_set_current_win(win)
assert(vim.fn.getcwd() == cwd, "Original cwd not restored")
vim.api.nvim_set_current_win(terminal_win)
assert(vim.fn.getcwd() == root, "Terminal cwd not restored")

-- Ask the child shell for its actual cwd and wait for its exit rather
-- than matching wrapped terminal output or polling for a partial file.
local report = root .. "/shell cwd.txt"
local job = assert(vim.b.terminal_job_id)
assert(vim.fn.chansend(job, "pwd -P > " .. vim.fn.shellescape(report) .. "; exit $?\r") > 0)
assert(vim.fn.jobwait({ job }, 5000)[1] == 0, "Terminal shell did not exit successfully")
assert(vim.deep_equal(vim.fn.readfile(report), { assert(vim.uv.fs_realpath(root)) }),
  "Wrong child shell cwd")
if vim.api.nvim_win_is_valid(terminal_win) then
  vim.api.nvim_win_close(terminal_win, true)
end
assert(vim.api.nvim_get_current_win() == win and vim.fn.getcwd() == cwd,
  "Original window or cwd not restored after closing terminal")
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim project terminal checks passed")
