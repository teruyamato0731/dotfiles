local missing = arg[1] == "missing"
assert(vim.fn.has("nvim-0.12") == 1, "Neovim 0.12+ required")
assert(vim.v.errmsg == "", vim.v.errmsg)
assert(vim.g.mapleader == " ")
assert(vim.o.number and vim.o.relativenumber and vim.o.undofile)
assert(vim.o.mouse == "a" and vim.o.clipboard == "")
assert(vim.g.clipboard == nil, "Clipboard provider must use native discovery")
assert(vim.fn.maparg("<C-p>", "n") == "", "Ctrl-P must remain native")
-- Nvim 0.12 installs its signature-help mapping even without an LSP client.
-- Preserve it in Insert and Select mode; only Normal Ctrl-S is customized.
for _, mode in ipairs({ "i", "s" }) do
  local mapping = vim.fn.maparg("<C-s>", mode, false, true)
  assert(mapping.desc == "vim.lsp.buf.signature_help()" and type(mapping.callback) == "function",
    "Ctrl-S must retain native signature help in mode " .. mode)
end
assert(vim.fn.maparg("<C-s>", "n", false, true).desc == "Write file",
  "Normal Ctrl-S must save the file")
assert(vim.fn.maparg("<Space>w", "n") ~= "")
assert(vim.fn.maparg("<Space>?", "n") ~= "")
assert(vim.fn.maparg("<Space>y", "n") == '"+y')
assert(vim.fn.maparg("<Space>y", "x") == '"+y')
assert(vim.fn.maparg("<Space>Y", "n") == '"+yy')
assert(vim.fn.maparg("<Space>tt", "n") ~= "")

if missing then
  for _, module in ipairs({ "which-key", "fzf-lua", "oil", "gitsigns", "lualine" }) do
    assert(not package.loaded[module], "Unexpected plugin load: " .. module)
  end
  assert(not package.loaded["config.lsp"], "Unexpected LSP setup")
  assert(not package.loaded["config.treesitter"], "Unexpected Treesitter setup")
  assert(not vim.uv.fs_stat(vim.fs.joinpath(vim.fn.stdpath("data"), "dotfiles-treesitter")),
    "Startup created parser directory")
  assert(vim.o.showmode, "Fallback should keep the native mode indicator")
  assert(vim.fn.maparg("<Space>ff", "n") == "", "Unexpected picker mapping")
  local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt")
  assert(not vim.uv.fs_stat(dir), "Normal startup must not create the package directory")
else
  for _, module in ipairs({ "which-key", "fzf-lua", "oil", "gitsigns", "lualine" }) do
    assert(package.loaded[module], "Plugin did not load: " .. module)
  end
  for _, executable in ipairs({ "fzf", "fd", "rg", "bat", "clangd-22", "ty", "ruff", "tombi", "tree-sitter" }) do
    assert(vim.fn.executable(executable) == 1, "Missing executable: " .. executable)
  end
  for _, keys in ipairs({ "ff", "fg", "fb", "fr", "fh", "f.", "gg", "e" }) do
    assert(vim.fn.maparg("<Space>" .. keys, "n") ~= "", "Missing mapping: " .. keys)
  end
  assert(package.loaded["nvim-treesitter"], "Treesitter plugin not loaded")
  assert(vim.fn.exists(":Oil") == 2, "Oil command unavailable")
  assert(vim.fn.exists(":FzfLua") == 2, "FzfLua command unavailable")
  assert(vim.fn.exists(":Gitsigns") == 2, "Gitsigns command unavailable")
  assert(require("lualine").get_config().options.globalstatus, "Lualine global statusline disabled")
  assert(not vim.o.showmode, "Duplicate mode indicator")

  local plugins = vim.pack.get(nil, { info = false })
  local lock = vim.json.decode(table.concat(vim.fn.readfile(
    vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")), "\n")).plugins
  assert(#plugins == vim.tbl_count(lock), "Unexpected package count")
  for _, plugin in ipairs(plugins) do
    assert(plugin.active, "Inactive plugin: " .. plugin.spec.name)
    local result = vim.system({ "git", "-C", plugin.path, "rev-parse", "HEAD" },
      { text = true }):wait()
    assert(result.code == 0 and vim.trim(result.stdout) == lock[plugin.spec.name].rev,
      "Incorrect Git revision: " .. plugin.spec.name)
  end
  -- Exercise repository detection, Gitsigns attachment, and Oil's local
  -- mappings in a disposable repository without using the actual worktree.
  -- The shell owns this fixture and removes it only after Nvim exits.
  -- Gitsigns can still run asynchronous Git commands after on_attach.
  local tmp = assert(arg[2], "Missing test repository path")
  local cwd = vim.fn.getcwd()
  vim.fn.mkdir(tmp .. "/nested", "p")
  local ok, err = xpcall(function()
    local function git(args)
      local result = vim.system(vim.list_extend({ "git", "-C", tmp }, args),
        { text = true }):wait()
      assert(result.code == 0, result.stderr)
    end
    git({ "init", "--quiet" })
    local file = tmp .. "/nested/example.txt"
    vim.fn.writefile({ "example" }, file)
    git({ "add", "--", "nested/example.txt" })
    git({ "-c", "user.name=Neovim check", "-c", "user.email=nvim@example.invalid",
      "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
      "commit", "--quiet", "-m", "Fixture" })
    vim.cmd.edit(vim.fn.fnameescape(file))
    assert(require("config.project").root() == tmp, "Wrong project root")
    assert(vim.wait(5000, function()
      return vim.fn.maparg("<Space>gp", "n", false, true).buffer == 1
    end, 20), "Gitsigns did not attach to tracked file")
    assert(vim.fn.maparg("]c", "n", false, true).buffer == 1, "Missing hunk navigation")
    require("oil").open(tmp .. "/nested")
    assert(vim.wait(5000, function()
      return vim.bo.filetype == "oil" and vim.fn.maparg("gP", "n") ~= ""
    end, 20), "Oil did not open the directory")
    assert(vim.fn.maparg("<C-p>", "n") == "", "Oil overwrote Ctrl-P")
    assert(vim.fn.maparg("<C-s>", "n", false, true).desc == "Write file",
      "Oil overwrote Normal Ctrl-S")
    assert(vim.fn.maparg("gS", "n") ~= "", "Missing Oil split mapping")
  end, debug.traceback)
  vim.cmd.enew()
  vim.cmd.cd(vim.fn.fnameescape(cwd))
  assert(ok, err)
end

-- Process scheduled startup callbacks before checking error state again.
vim.wait(100, function() return false end, 10)
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim checks passed (" .. (missing and "missing plugins" or "locked plugins") .. ")")
