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
  html = { '<div class="example">Hello</div>' },
  kdl = { 'arg "<name>"' },
}
for ft, lines in pairs(samples) do
  local buf = buffer(ft, lines)
  vim.api.nvim_buf_delete(buf, { force = true })
end

-- Test real Markdown injection and capture names, not just parser presence.
local markdown_lines = {
  "# Heading",
  "",
  "**bold** and *italic* and ***both***",
  "",
  '<div class="block">Block</div>',
  "",
  'Inline <span class="inline">text</span>.',
}
local markdown, markdown_parser = buffer("markdown", markdown_lines)
local function capture(row, needle, lang, name)
  local col = assert(markdown_lines[row]:find(needle, 1, true), needle) - 1
  local captures = vim.treesitter.get_captures_at_pos(markdown, row - 1, col)
  assert(vim.iter(captures):any(function(item)
    return item.lang == lang and item.capture == name
  end), ("Missing %s.%s for %s: %s"):format(name, lang, needle, vim.inspect(captures)))
end
local function highlight(name, fg, style)
  local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
  assert(hl.fg == fg and (not style or hl[style]),
    "Unexpected Markdown/HTML highlight: " .. name .. " " .. vim.inspect(hl))
end
capture(1, "Heading", "markdown", "markup.heading.1")
capture(3, "bold", "markdown_inline", "markup.strong")
capture(3, "italic", "markdown_inline", "markup.italic")
capture(3, "both", "markdown_inline", "markup.strong")
capture(3, "both", "markdown_inline", "markup.italic")
highlight("@markup.strong.markdown_inline", 0xf92672, "bold")
highlight("@markup.italic.markdown_inline", 0xe42e70, "italic")
highlight("@markup.heading.markdown", 0xfd971f, "bold")
for level = 1, 6 do
  local name = "@markup.heading." .. level .. ".markdown"
  highlight(name, 0xfd971f)
  assert(not vim.api.nvim_get_hl(0, { name = name, link = false }).bold,
    "Heading level style changed: " .. name)
end
assert(markdown_parser:children().html, "Markdown HTML block injection missing")
local inline = assert(markdown_parser:children().markdown_inline, "Markdown inline parser missing")
assert(inline:children().html, "Markdown inline HTML injection missing")
for _, sample in ipairs({ { 5, "div", "block" }, { 7, "span", "inline" } }) do
  capture(sample[1], sample[2], "html", "tag")
  capture(sample[1], "class", "html", "tag.attribute")
  capture(sample[1], '"' .. sample[3] .. '"', "html", "string")
end
highlight("@tag", 0xf92672)
highlight("@tag.attribute", 0x66d9ef)
highlight("@string", 0xe6db74)
vim.api.nvim_buf_delete(markdown, { force = true })
print("Neovim Markdown HTML injection and emphasis checks passed")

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
