local missing = arg[1] == "missing"
assert(vim.fn.has("nvim-0.12") == 1, "Neovim 0.12+ required")
assert(vim.v.errmsg == "", vim.v.errmsg)
assert(vim.g.mapleader == " ")
assert(vim.o.number and vim.o.relativenumber and vim.o.undofile)
assert(vim.o.mouse == "a" and vim.o.clipboard == "")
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

if missing then
  assert(not package.loaded["which-key"], "Unexpected plugin load")
  local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt")
  assert(not vim.uv.fs_stat(dir), "Normal startup must not create the package directory")
else
  assert(package.loaded["which-key"], "Which-key did not load")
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
end

-- Process scheduled startup callbacks before checking error state again.
vim.wait(100, function() return false end, 10)
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim checks passed (" .. (missing and "missing plugins" or "locked plugins") .. ")")
