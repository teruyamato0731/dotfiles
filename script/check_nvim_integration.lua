-- This process starts with -u NONE. No real GUI clipboard or plugins
-- are needed, and all environment overrides are local to this process.
local config = assert(arg[1])
local fixture = assert(arg[2])
vim.opt.runtimepath:prepend(config)
require("config.options")
require("config.keymaps")

local clipboard = require("config.clipboard")
local function tools(names)
  return function(name)
    return names[name] and 1 or 0
  end
end

local none = tools({})
local wezterm = { TERM_PROGRAM = "WezTerm" }
assert(clipboard.use_osc52(wezterm, none))
assert(clipboard.use_osc52({ TERM_PROGRAM = "WezTerm", DISPLAY = ":0" }, none))
assert(not clipboard.use_osc52({}, none))
assert(not clipboard.use_osc52({ TERM_PROGRAM = "vscode" }, none))
assert(not clipboard.use_osc52({ TERM_PROGRAM = "WezTerm", TMUX = "/tmp/tmux" }, none))
assert(not clipboard.use_osc52({ TERM_PROGRAM = "WezTerm", STY = "screen" }, none))
assert(not clipboard.use_osc52({ TERM_PROGRAM = "WezTerm", WAYLAND_DISPLAY = "wayland-0" },
  tools({ ["wl-copy"] = true, ["wl-paste"] = true })))
assert(not clipboard.use_osc52({ TERM_PROGRAM = "WezTerm", DISPLAY = ":0" },
  tools({ xclip = true })))

vim.env.TERM_PROGRAM = "WezTerm"
for _, key in ipairs({ "DISPLAY", "WAYLAND_DISPLAY", "TMUX", "STY" }) do
  vim.env[key] = nil
end
local writes = {}
local osc52 = require("vim.ui.clipboard.osc52")
osc52.copy = function(reg)
  return function(lines, regtype)
    writes[#writes + 1] = { reg = reg, lines = lines, regtype = regtype }
  end
end
osc52.paste = function()
  error("OSC 52 reads must not be configured")
end
vim.g.clipboard = false
clipboard.setup()
assert(vim.g.clipboard == false, "Explicit provider setting must be preserved")
vim.g.clipboard = nil
clipboard.setup()
assert(vim.g.clipboard.name == "WezTerm OSC 52 (copy-only)")
assert(vim.o.clipboard == "", "Unnamed register must remain internal")
assert(vim.fn.has("clipboard") == 1, "Custom clipboard provider not initialized")

vim.fn.setreg('"', "internal text", "v")
vim.fn.setreg("+", "clipboard text", "v")
vim.fn.setreg("*", "primary text", "v")
assert(#writes == 2 and writes[1].reg == "+" and writes[2].reg == "*",
  "Explicit writes did not reach the OSC 52 provider")
assert(writes[1].lines[1] == "clipboard text" and writes[2].lines[1] == "primary text")
assert(vim.fn.getreg('"') == "internal text", "Explicit clipboard copy changed unnamed register")

local notified = false
local notify = vim.notify
vim.notify = function(message)
  assert(message:find("copy%-only"), "Unexpected clipboard message")
  notified = true
end
assert(vim.fn.getreg("+") == "", "Copy-only provider must not return stale clipboard content")
assert(notified, "Clipboard read should explain terminal paste")
vim.notify = notify
assert(#writes == 2, "Clipboard read triggered a write")

-- Real terminal integration with a path containing spaces, separate cwd
-- and a native shell. Keep the fixture alive until Nvim exits.
local root = vim.fs.joinpath(fixture, "project root")
local subdir = vim.fs.joinpath(root, "nested")
vim.fn.mkdir(vim.fs.joinpath(root, ".git"), "p")
vim.fn.mkdir(subdir, "p")
local file = vim.fs.joinpath(subdir, "example.txt")
assert(vim.fn.writefile({ "example" }, file) == 0)
vim.cmd.edit(vim.fn.fnameescape(file))
local original_win = vim.api.nvim_get_current_win()
local original_cwd = vim.fn.getcwd()
local original_global_cwd = vim.fn.getcwd(-1)
local original_local_scope = vim.fn.haslocaldir(original_win)
local original_buf = vim.api.nvim_get_current_buf()
vim.o.shell = "/bin/sh"
require("config.terminal").open()
vim.cmd.stopinsert()
local terminal_win = vim.api.nvim_get_current_win()
local terminal_buf = vim.api.nvim_get_current_buf()
assert(terminal_win ~= original_win, "Terminal must open in a split")
assert(vim.bo[terminal_buf].buftype == "terminal", "Expected native terminal buffer")
assert(vim.fn.getcwd() == root, "Terminal did not start at project root")
assert(vim.api.nvim_win_get_buf(original_win) == original_buf, "File window changed")
-- getcwd() without arguments reads the process cwd; nvim_win_call()
-- temporarily selects a window but is not an actual window-enter action.
-- Query the directory scope explicitly, then exercise a real switch.
assert(vim.fn.getcwd(original_win) == original_cwd, "Terminal changed original window cwd")
assert(vim.fn.getcwd(-1) == original_global_cwd, "Terminal changed global cwd")
assert(vim.fn.haslocaldir(original_win) == original_local_scope,
  "Terminal changed original window directory scope")
vim.api.nvim_set_current_win(original_win)
assert(vim.fn.getcwd() == original_cwd, "Original cwd not restored on window switch")
vim.api.nvim_set_current_win(terminal_win)
assert(vim.fn.getcwd() == root, "Terminal cwd not restored on window switch")
local job = assert(vim.b[terminal_buf].terminal_job_id)
assert(job > 0)
-- Verify the actual shell, not its rendered terminal screen. Long
-- paths can wrap, and headless terminal redraws are asynchronous.
-- Use an absolute fixture path and quote it for the interactive shell.
local report = vim.fs.joinpath(fixture, "shell cwd.txt")
local staged = report .. ".tmp"
local command = "pwd -P > " .. vim.fn.shellescape(staged)
  .. " && mv -- " .. vim.fn.shellescape(staged) .. " " .. vim.fn.shellescape(report)
assert(vim.fn.chansend(job, command .. "\r") > 0, "Failed to send terminal command")
assert(vim.wait(5000, function()
  return vim.uv.fs_stat(report) ~= nil
end, 20), "Terminal shell did not write cwd report; terminal output: "
  .. vim.inspect(vim.api.nvim_buf_get_lines(terminal_buf, 0, -1, false)))
local actual = vim.fn.readfile(report)
local expected = assert(vim.uv.fs_realpath(root))
assert(vim.deep_equal(actual, { expected }),
  "Terminal shell cwd mismatch: expected " .. expected .. ", got " .. vim.inspect(actual))

-- Cleanly exit the shell. Some native terminal configurations close
-- the window on exit; otherwise close it explicitly.
assert(vim.fn.chansend(job, "exit\r") > 0, "Failed to send shell exit")
assert(vim.fn.jobwait({ job }, 5000)[1] == 0, "Terminal shell did not exit successfully")
if vim.api.nvim_win_is_valid(terminal_win) then
  vim.api.nvim_win_close(terminal_win, true)
end
assert(vim.api.nvim_get_current_win() == original_win, "Original file window not restored")
assert(vim.fn.getcwd() == original_cwd, "Original cwd not restored after closing terminal")
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim clipboard and project terminal checks passed")
