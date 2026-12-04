-- As with the C/C++ and Python tests, the shell retains fixtures until
-- Neovim has exited. Do not delete a running server's workspace.
local root = assert(arg[1], "Missing additional LSP fixture path")
assert(vim.v.errmsg == "", vim.v.errmsg)
vim.fn.mkdir(root .. "/mise", "p")

local function write(name, lines)
  local path = root .. "/" .. name
  assert(vim.fn.writefile(lines, path) == 0)
  return path
end

-- Project-local settings make the tests independent of external schemas
-- and user formatting rules. These do not change the user's projects.
write(".luarc.json", { "{}" })
write(".stylua.toml", { 'indent_type = "Spaces"', "indent_width = 2" })
write("tombi.toml", { "[schema]", "enabled = false" })
write(".marksman.toml", {})
local lua = write("example.lua", { "local x={a=1}", "return x" })
local toml = write("example.toml", { "value=1" })
local markdown = write("README.md", { "# Example", "", "[Other](other.md)" })
write("other.md", { "# Other" })

local function open(path, servers)
  vim.cmd.edit(vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  assert(vim.wait(20000, function()
    for _, name in ipairs(servers) do
      local clients = vim.lsp.get_clients({ bufnr = buf, name = name })
      if #clients ~= 1 or not clients[1].initialized then
        return false
      end
    end
    return true
  end, 50), "LSP clients did not attach: " .. table.concat(servers, ", "))
  assert(vim.fn.maparg("<Space>cf", "n", false, true).buffer == 1, "Missing format mapping")
  assert(vim.fn.maparg("<C-p>", "n") == "", "Normal Ctrl-P changed")
  assert(vim.fn.maparg("<C-s>", "i", false, true).desc == "vim.lsp.buf.signature_help()")
  return buf
end

local function client(buf, name)
  return assert(vim.lsp.get_clients({ bufnr = buf, name = name })[1], "Missing client: " .. name)
end

local function check_format(buf, path, formatter)
  assert(vim.wait(20000, function()
    return #vim.lsp.get_clients({
      bufnr = buf, name = formatter, method = "textDocument/formatting",
    }) == 1
  end, 50), "Formatting capability unavailable: " .. formatter)
  local before = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  vim.bo[buf].modified = true
  vim.cmd.write()
  assert(vim.deep_equal(before, vim.fn.readfile(path)), "Unexpected format on save")
  require("config.lsp").format(buf)
  assert(not vim.deep_equal(before, vim.api.nvim_buf_get_lines(buf, 0, -1, false)),
    "Manual formatting did not change buffer: " .. formatter)
  assert(vim.deep_equal(before, vim.fn.readfile(path)), "Manual formatting wrote the file")
  vim.cmd.write()
end

local function check_diagnostic(buf, name, predicate)
  local c = client(buf, name)
  local prefix = ("nvim.lsp.%s.%d"):format(name, c.id)
  assert(vim.wait(20000, function()
    for namespace, info in pairs(vim.diagnostic.get_namespaces()) do
      if info.name == prefix or vim.startswith(info.name or "", prefix .. ".") then
        for _, diagnostic in ipairs(vim.diagnostic.get(buf, { namespace = namespace })) do
          if predicate(diagnostic) then
            return true
          end
        end
      end
    end
    return false
  end, 50), "Expected diagnostic missing: " .. name .. " " .. vim.inspect(vim.diagnostic.get(buf)))
end

local lua_buf = open(lua, { "lua_ls", "stylua" })
local ls = client(lua_buf, "lua_ls")
assert(ls:supports_method("textDocument/completion", lua_buf), "LuaLS completion unavailable")
assert(ls:supports_method("textDocument/definition", lua_buf), "LuaLS definition unavailable")
assert(not ls:supports_method("textDocument/formatting", lua_buf), "LuaLS formatter not disabled")
assert(vim.fn.maparg("<C-Space>", "i", false, true).buffer == 1, "Missing completion mapping")
local workspace = (ls.config.settings.Lua or {}).workspace or {}
assert(not workspace.library or not vim.tbl_contains(workspace.library, vim.env.VIMRUNTIME),
  "Neovim library leaked into unrelated Lua workspace")
check_format(lua_buf, lua, "stylua")

local bad_lua = write("diagnostics.lua", { "return definitely_undefined_global" })
local bad_lua_buf = open(bad_lua, { "lua_ls", "stylua" })
check_diagnostic(bad_lua_buf, "lua_ls", function(d)
  return d.code == "undefined-global"
end)

local toml_buf = open(toml, { "tombi" })
check_format(toml_buf, toml, "tombi")
assert(#vim.lsp.get_clients({ bufnr = toml_buf, name = "mise" }) == 0,
  "mise LSP attached to ordinary TOML")
local bad_toml = write("diagnostics.toml", { "value = ]" })
local bad_toml_buf = open(bad_toml, { "tombi" })
check_diagnostic(bad_toml_buf, "tombi", function(d)
  return d.severity == vim.diagnostic.severity.ERROR
end)

local md_buf = open(markdown, { "marksman" })
assert(client(md_buf, "marksman"):supports_method("textDocument/definition", md_buf),
  "Marksman definition unavailable")

-- The installer supplies mise. Check its optional editor integration
-- against the same minimum supported API, without altering user configs.
if vim.fn.executable("mise") == 1 then
  local mise_path = write("mise.toml", { "[settings]", "colr = true" })
  local mise_buf = open(mise_path, { "tombi", "mise" })
  local c = client(mise_buf, "mise")
  for _, method in ipairs({ "textDocument/hover", "textDocument/completion", "textDocument/formatting" }) do
    assert(not c:supports_method(method, mise_buf), "Duplicate mise capability: " .. method)
  end
  assert(c:supports_method("textDocument/definition", mise_buf), "mise task definition unavailable")
  check_diagnostic(mise_buf, "mise", function(d)
    return d.code == "unknown-key"
  end)
  local profile = write("mise/config.dev.toml", { "[tasks.example]", 'run = "true"' })
  open(profile, { "tombi", "mise" })
  print("Supplemental mise LSP checks passed")
end

-- Exercise the managed Lua workspace by opening an existing file without
-- writing to it. Resolve symlinks before comparing root directories.
local config = vim.fn.stdpath("config")
local config_buf = open(vim.fs.joinpath(config, "init.lua"), { "lua_ls", "stylua" })
local managed = client(config_buf, "lua_ls")
assert(vim.uv.fs_realpath(managed.root_dir) == vim.uv.fs_realpath(config),
  "Managed Lua workspace did not use the Neovim config root")
assert(vim.tbl_contains(managed.config.settings.Lua.workspace.library, vim.env.VIMRUNTIME),
  "Neovim runtime library missing")
vim.wait(100, function() return false end, 10)
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim additional LSP checks passed (LuaLS, StyLua, Tombi, Marksman)")
