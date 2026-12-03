-- The shell owns this directory until Nvim has exited, including any
-- asynchronous LSP shutdown and Git callbacks.
local root = assert(arg[1], "Missing LSP fixture path")
assert(vim.v.errmsg == "", vim.v.errmsg)
vim.fn.mkdir(root, "p")

local function write(name, lines)
  local path = root .. "/" .. name
  assert(vim.fn.writefile(lines, path) == 0)
  return path
end

write("compile_flags.txt", { "-std=c++23" })
write("pyproject.toml", {
  "[tool.ruff]",
  "line-length = 88",
})

local cpp = write("example.cpp", { "int main(){return 0;}" })
local python = write("example.py", { "value=1" })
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
  assert(vim.fn.maparg("gd", "n", false, true).buffer == 1, "Missing definition mapping")
  assert(vim.fn.maparg("<Space>cf", "n", false, true).buffer == 1, "Missing format mapping")
  assert(vim.fn.maparg("<C-Space>", "i", false, true).buffer == 1, "Missing completion mapping")
  assert(vim.fn.maparg("<C-p>", "n") == "", "Normal Ctrl-P changed")
  assert(vim.fn.maparg("<C-s>", "i", false, true).desc == "vim.lsp.buf.signature_help()")
  return buf
end

local function check_format(buf, path, formatter)
  -- Some servers (notably Ruff) register formatting dynamically after
  -- initialization. Attachment alone does not imply formatting readiness.
  assert(vim.wait(20000, function()
    return #vim.lsp.get_clients({
      bufnr = buf,
      name = formatter,
      method = "textDocument/formatting",
    }) > 0
  end, 50), "Formatting capability not registered: " .. formatter)
  local before = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  -- Force a write even if the buffer has not changed, to detect any save hook.
  vim.bo[buf].modified = true
  vim.cmd.write()
  assert(vim.deep_equal(before, vim.fn.readfile(path)), "Unexpected format on save")
  require("config.lsp").format(buf)
  assert(not vim.deep_equal(before, vim.api.nvim_buf_get_lines(buf, 0, -1, false)),
    "Manual formatting did not change buffer")
  assert(vim.deep_equal(before, vim.fn.readfile(path)), "Manual formatting wrote the file")
  vim.cmd.write()
end

local cppbuf = open(cpp, { "clangd" })
local clangd = vim.lsp.get_clients({ bufnr = cppbuf, name = "clangd" })[1]
assert(clangd.config.cmd[1] == "clangd-22", "Unexpected clangd executable")
check_format(cppbuf, cpp, "clangd")
local pybuf = open(python, { "ty", "ruff" })
local ty = vim.lsp.get_clients({ bufnr = pybuf, name = "ty" })[1]
local ruff = vim.lsp.get_clients({ bufnr = pybuf, name = "ruff" })[1]
assert(ty:supports_method("textDocument/completion", pybuf), "ty completion unavailable")
assert(ty:supports_method("textDocument/hover", pybuf), "ty hover unavailable")
assert(not ruff.server_capabilities.hoverProvider, "Ruff hover should be disabled")
check_format(pybuf, python, "ruff")

-- Check diagnostics on opening a separate fixture after both servers
-- have completed initialization and Ruff has registered formatting.
-- This isolates diagnostic delivery from rapid formatting/write changes.
local diagnostic_path = write("diagnostics.py", {
  "import os",
  'value: int = "text"',
})
local diagnostic_buf = open(diagnostic_path, { "ty", "ruff" })
ty = vim.lsp.get_clients({ bufnr = diagnostic_buf, name = "ty" })[1]
ruff = vim.lsp.get_clients({ bufnr = diagnostic_buf, name = "ruff" })[1]

-- Inspect the namespaces actually populated by Neovim. A pull provider
-- may register an identifier dynamically rather than declare it in the
-- initial server capabilities. Do not assume a single pull namespace.
local function has_diagnostic(client, predicate)
  local prefix = ("nvim.lsp.%s.%d"):format(client.name, client.id)
  for namespace, info in pairs(vim.diagnostic.get_namespaces()) do
    if info.name == prefix or vim.startswith(info.name or "", prefix .. ".") then
      for _, diagnostic in ipairs(vim.diagnostic.get(diagnostic_buf, { namespace = namespace })) do
        if predicate(diagnostic) then
          return true
        end
      end
    end
  end
  return false
end

local function has_ty_error()
  return has_diagnostic(ty, function(diagnostic)
    return diagnostic.lnum == 1 and diagnostic.severity == vim.diagnostic.severity.ERROR
  end)
end

local function has_ruff_error()
  return has_diagnostic(ruff, function(diagnostic)
    return diagnostic.lnum == 0 and diagnostic.code == "F401"
  end)
end

if not vim.wait(20000, function()
  return has_ty_error() and has_ruff_error()
end, 50) then
  -- Keep enough evidence in CI to distinguish a missing server response
  -- from an incorrect namespace, severity, or rule-code assertion.
  for namespace, info in pairs(vim.diagnostic.get_namespaces()) do
    local diagnostics = vim.diagnostic.get(diagnostic_buf, { namespace = namespace })
    if #diagnostics > 0 then
      print(("Diagnostics in %s: %s"):format(info.name, vim.inspect(diagnostics)))
    end
  end
  for _, client in ipairs({ ty, ruff }) do
    print(("%s diagnostic provider: %s"):format(client.name,
      vim.inspect(client.server_capabilities.diagnosticProvider)))
    print(("%s supports pull diagnostics: %s"):format(client.name,
      tostring(client:supports_method("textDocument/diagnostic", diagnostic_buf))))
  end
  error(("Missing diagnostics: ty invalid assignment=%s, Ruff F401=%s"):format(
    tostring(has_ty_error()), tostring(has_ruff_error())))
end
print("Independent ty and Ruff diagnostic checks passed")

vim.wait(100, function() return false end, 10)
assert(vim.v.errmsg == "", vim.v.errmsg)
print("Neovim LSP checks passed (clangd, ty, Ruff)")
