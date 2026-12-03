local config = vim.fn.stdpath("config")
local managed = vim.fs.joinpath(vim.env.HOME, "dotfiles", ".config", "nvim")
assert(vim.uv.fs_realpath(config) == vim.uv.fs_realpath(managed)
  and vim.uv.fs_realpath(managed) ~= nil,
  "Neovim config is not the managed dotfiles config; refusing to sync")

vim.opt.runtimepath:prepend(config)
require("config.packages").sync()
print("Neovim plugins match nvim-pack-lock.json")
