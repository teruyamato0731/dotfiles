local M = {}

-- Select one formatter, rather than applying every attached server's edits.
-- Future language support can extend this table.
local formatters = {
  c = "clangd",
  cpp = "clangd",
  python = "ruff",
  lua = "stylua",
  toml = "tombi",
}

function M.format(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local name = formatters[vim.bo[bufnr].filetype]
  if not name then
    vim.notify("No configured formatter for this filetype", vim.log.levels.WARN)
    return
  end
  local clients = vim.lsp.get_clients({ bufnr = bufnr, name = name, method = "textDocument/formatting" })
  if #clients == 0 then
    vim.notify("No configured formatter attached to this buffer", vim.log.levels.WARN)
    return
  end
  vim.lsp.buf.format({ bufnr = bufnr, id = clients[1].id, async = false, timeout_ms = 5000 })
end

local function on_attach(event)
  local bufnr = event.buf
  local client = vim.lsp.get_client_by_id(event.data.client_id)
  if not client then
    return
  end

  -- ty owns Python hover, completion and language navigation.
  -- Ruff still provides diagnostics, code actions and formatting.
  if client.name == "ruff" then
    client.server_capabilities.hoverProvider = false
  elseif client.name == "lua_ls" then
    -- StyLua owns Lua formatting; LuaLS owns language intelligence.
    client.server_capabilities.documentFormattingProvider = false
    client.server_capabilities.documentRangeFormattingProvider = false
  end

  local function map(lhs, rhs, desc)
    vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
  end

  if client:supports_method("textDocument/definition", bufnr) then
    map("gd", vim.lsp.buf.definition, "Go to definition")
  end
  if client:supports_method("textDocument/declaration", bufnr) then
    map("gD", vim.lsp.buf.declaration, "Go to declaration")
  end

  -- Keep the native gr* and K mappings (including code action and rename).
  -- Provide mnemonic aliases without replacing the built-in keys.
  map("<leader>ca", vim.lsp.buf.code_action, "Code action")
  map("<leader>cr", vim.lsp.buf.rename, "Rename symbol")
  map("<leader>cf", function()
    M.format(bufnr)
  end, "Format buffer")
  map("<leader>cd", vim.diagnostic.open_float, "Line diagnostics")
  map("<leader>cq", vim.diagnostic.setqflist, "Diagnostics to quickfix")

  if client:supports_method("textDocument/completion", bufnr) then
    vim.lsp.completion.enable(true, client.id, bufnr, { autotrigger = true })
    vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get,
      { buffer = bufnr, desc = "Request LSP completion" })
  end
end

-- The local .luarc.json gives the managed Neovim configuration its own
-- workspace inside the dotfiles repository. Do not add Neovim's runtime
-- or LuaJIT assumptions to WezTerm, Yazi, or unrelated Lua projects.
local function configure_neovim_lua(client)
  local root = client.root_dir
  local config = vim.uv.fs_realpath(vim.fn.stdpath("config"))
  if not root or not config or vim.uv.fs_realpath(root) ~= config then
    return
  end
  client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua or {}, {
    runtime = { version = "LuaJIT" },
    workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
  })
end

-- Match the config names handled by mise v2026.11.1's LSP. Restrict
-- attachment as well as the server's own document filtering so ordinary
-- TOML buffers do not start an unnecessary second client.
local function mise_root(bufnr, on_dir)
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path == "" then
    return
  end
  local name = vim.fs.basename(path)
  local stem = name:match("^%.?(.-)%.toml$")
  if not stem then
    return
  end
  local first = stem:match("^[^.]+")
  local dir = vim.fs.dirname(path)
  local parent = vim.fs.basename(dir)
  local grandparent = vim.fs.basename(vim.fs.dirname(dir))
  local function is_mise_dir(part)
    return part == "mise" or part == ".mise"
  end
  if first == "mise" or (first == "config" and is_mise_dir(parent))
    or (parent == "conf.d" and is_mise_dir(grandparent)) then
    on_dir(dir)
  end
end

function M.setup()
  vim.opt.completeopt = { "menu", "menuone", "noselect", "popup" }
  vim.diagnostic.config({
    severity_sort = true,
    update_in_insert = false,
    underline = true,
    virtual_text = { spacing = 2, prefix = "●" },
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = "E",
        [vim.diagnostic.severity.WARN] = "W",
        [vim.diagnostic.severity.INFO] = "I",
        [vim.diagnostic.severity.HINT] = "H",
      },
    },
    float = { source = "if_many" },
  })

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("DotfilesLspAttach", { clear = true }),
    callback = on_attach,
  })

  -- Keep the upstream root markers and language IDs, but use the Ubuntu
  -- versioned executable rather than an unrelated clangd on PATH.
  vim.lsp.config("clangd", { cmd = { "clangd-22" } })
  vim.lsp.config("lua_ls", { on_init = configure_neovim_lua })
  -- Tombi is the primary TOML server. mise adds task navigation and
  -- mise-specific diagnostics, not a second formatter/completion source.
  vim.lsp.config("mise", {
    root_dir = mise_root,
    init_options = { formatting = false, hover = false, completion = false },
  })

  -- No global compiler flags, Python interpreter, or project lint rules.
  local servers = {
    clangd = "clangd-22",
    ty = "ty",
    ruff = "ruff",
    lua_ls = "lua-language-server",
    stylua = "stylua",
    tombi = "tombi",
    marksman = "marksman",
  }
  for name, executable in pairs(servers) do
    if vim.fn.executable(executable) == 1 then
      vim.lsp.enable(name)
    else
      vim.schedule(function()
        local hint = name == "clangd" and "Install the clangd-22 APT package." or "Run mise install."
        vim.notify("LSP disabled: " .. name .. " (" .. executable .. " not found). " .. hint,
          vim.log.levels.WARN)
      end)
    end
  end

  -- Optional supplement; the four standalone tools above do not depend
  -- on mise LSP. The repository minimum mise version supports this API.
  if vim.fn.executable("mise") == 1 then
    vim.lsp.enable("mise")
  end

  require("which-key").add({ { "<leader>c", group = "Code" } })
end

return M
