-- Exercise the case where the plugin is installed but parsers are missing
-- without touching the real installation or loading the full config.
if arg[1] == "missing" then
  vim.opt.runtimepath:prepend(assert(arg[2]))
  vim.opt.runtimepath:prepend(assert(arg[3]))
  assert(require("config.treesitter").setup() == false, "Missing parser set must fall back")
  assert(not vim.uv.fs_stat(vim.fs.joinpath(vim.fn.stdpath("data"), "dotfiles-treesitter")),
    "Fallback created parser directory")
  assert(vim.v.errmsg == "", vim.v.errmsg)
  print("Neovim Treesitter fallback check passed")
  return
end

-- Run in a separate Nvim process; LSP servers are not needed here.
vim.lsp.enable({ "clangd", "ty", "ruff", "tombi", "mise" }, false)
local function buffer(ft, lines, name)
  local buf = vim.api.nvim_create_buf(false, true)
  if name then
    vim.api.nvim_buf_set_name(buf, name)
  end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = ft
  assert(vim.treesitter.highlighter.active[buf], "Treesitter did not start: " .. ft)
  local parser = assert(vim.treesitter.get_parser(buf))
  local trees = assert(parser:parse(true))
  assert(trees[1] and not trees[1]:root():has_error(), "Parse error: " .. ft)
  assert(vim.treesitter.query.get(parser:lang(), "highlights"), "Missing highlights: " .. ft)
  return buf, parser
end

local samples = {
  c = { "int main(void) { return 0; }" },
  cpp = { "int main() { return 0; }" },
  python = { "def greet():", "    return 'hello'" },
  sh = { "#!/bin/bash", "echo hello" },
  toml = { "[example]", "value = 1" },
  json = { '{"value": 1}' },
  yaml = { "value: 1" },
  lua = { "local value = 1" },
  markdown = { "# Heading", "", "**bold**" },
  kdl = { 'arg "<name>"' },
}
for ft, lines in pairs(samples) do
  local buf = buffer(ft, lines)
  vim.api.nvim_buf_delete(buf, { force = true })
end

local root = vim.fn.tempname()
local lines = { "[tasks.example]", 'run = "echo hello"' }
local buf, parser = buffer("toml", lines, root .. "/mise.toml")
assert(parser:children().bash, "mise run Bash injection missing")
vim.api.nvim_buf_delete(buf, { force = true })

buf, parser = buffer("toml", lines, root .. "/other.toml")
assert(not parser:children().bash, "Bash injection leaked into unrelated TOML")
vim.api.nvim_buf_delete(buf, { force = true })

buf, parser = buffer("toml", {
  "[tasks.example]", "run = '''", "#!/usr/bin/env python3", "print('hello')", "'''",
}, root .. "/mise/config.dev.toml")
assert(parser:children().python, "mise profile Python injection missing")
vim.api.nvim_buf_delete(buf, { force = true })

buf, parser = buffer("toml", {
  "[tasks.example]", "run = '''", "echo hello", "'''",
}, root .. "/mise.toml")
assert(parser:children().bash, "Multiline mise Bash injection missing")
vim.api.nvim_buf_delete(buf, { force = true })

buf, parser = buffer("sh", {
  "#!/bin/bash", '# [MISE] description="Example"', '# [USAGE] arg "<name>"', "echo hello",
})
assert(parser:children().toml, "MISE metadata injection missing")
assert(parser:children().kdl, "USAGE metadata injection missing")
vim.api.nvim_buf_delete(buf, { force = true })

assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim Treesitter parsing and injection checks passed")
