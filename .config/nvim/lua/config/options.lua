vim.g.mapleader = " "
vim.g.maplocalleader = " "

local opt = vim.opt
opt.number = true
opt.relativenumber = true
opt.mouse = "a"
opt.undofile = true
opt.ignorecase = true
opt.smartcase = true
opt.hlsearch = true
opt.incsearch = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.scrolloff = 5
opt.splitright = true
opt.splitbelow = true
opt.termguicolors = true
opt.wrap = false
opt.updatetime = 300
opt.timeoutlen = 500
opt.confirm = true
opt.autoread = true
opt.showmode = true
opt.showmatch = true
opt.laststatus = 2

-- Keep the stock colorscheme, filetype indentation, EditorConfig, and
-- unnamed register behavior. Project settings take precedence.
