local M = {}

-- C++ queries inherit C queries; install both from the same locked plugin.
-- Lua, Markdown (including inline Markdown), Vim and help use Nvim's
-- bundled parsers. KDL is needed for mise USAGE comment highlighting.
M.parsers = { "bash", "c", "cpp", "html", "json", "kdl", "python", "toml", "yaml" }

-- HTML highlights inherit a query-only dependency from the locked plugin.
local query_dependencies = { "html_tags" }

local function install_dir()
  return vim.fs.joinpath(vim.fn.stdpath("data"), "dotfiles-treesitter")
end

local function plugin_queries()
  local path = vim.api.nvim_get_runtime_file("lua/nvim-treesitter/parsers.lua", false)[1]
  assert(path, "Locked nvim-treesitter checkout not on runtimepath")
  return vim.fs.joinpath(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(path))), "runtime", "queries")
end

-- The pinned nvim-treesitter checkout is the source of truth for parser
-- revisions and queries. Check only our own dedicated installation.
local function pending()
  local specs = require("nvim-treesitter.parsers")
  local root = install_dir()
  local queries = plugin_queries()
  local missing = {}
  local function queries_match(lang)
    local expected = vim.uv.fs_realpath(vim.fs.joinpath(queries, lang))
    local actual = vim.uv.fs_realpath(vim.fs.joinpath(root, "queries", lang))
    return expected and actual == expected
      and vim.uv.fs_stat(vim.fs.joinpath(root, "queries", lang, "highlights.scm"))
  end
  for _, lang in ipairs(M.parsers) do
    local spec = assert(specs[lang], "Unknown parser: " .. lang)
    local info = assert(spec.install_info, "Missing parser source: " .. lang)
    assert(info.revision and not info.queries and not info.path,
      "Unexpected parser installation definition: " .. lang)
    local binary = vim.fs.joinpath(root, "parser", lang .. ".so")
    local revision = vim.fs.joinpath(root, "parser-info", lang .. ".revision")
    local revision_stat = vim.uv.fs_stat(revision)
    local ok, lines = false, nil
    if revision_stat and revision_stat.type == "file" then
      ok, lines = pcall(vim.fn.readfile, revision)
    end
    if not vim.uv.fs_stat(binary) or not ok or lines[1] ~= info.revision
      or not queries_match(lang) then
      missing[#missing + 1] = lang
    end
  end
  for _, lang in ipairs(query_dependencies) do
    assert(specs[lang] and not specs[lang].install_info, "Unexpected query dependency: " .. lang)
    if not queries_match(lang) then
      missing[#missing + 1] = lang
    end
  end
  return missing
end

local function configure()
  local ts = require("nvim-treesitter")
  ts.setup({ install_dir = install_dir() })
  return ts
end

function M.sync()
  -- Nvim caches the expanded runtime search path, excluding directories
  -- that do not yet exist. Create the managed root before setup registers
  -- it and before pending() performs its first runtime-file lookup.
  vim.fn.mkdir(install_dir(), "p")
  local ts = configure()
  local missing = pending()
  if #missing > 0 then
    -- Force only missing, stale or incomplete entries. The upstream API
    -- resolves declared dependencies and downloads its pinned revisions.
    assert(ts.install(missing, { force = true, max_jobs = 2, summary = true }):wait(300000),
      "Treesitter parser installation failed")
  end
  assert(#pending() == 0, "Treesitter parser revisions or queries do not match the locked plugin")
  -- Re-register after installation so the runtime search cache also sees
  -- a root created during this sync. Keep validation on the normal API.
  vim.opt.runtimepath:remove(install_dir())
  vim.opt.runtimepath:prepend(install_dir())
  for _, lang in ipairs(M.parsers) do
    local path = vim.fs.joinpath(install_dir(), "parser", lang .. ".so")
    assert(vim.treesitter.language.add(lang, { path = path }), "Cannot load parser: " .. lang)
    assert(vim.treesitter.query.get(lang, "highlights"),
      "Missing highlight query: " .. lang .. " (runtime files: "
        .. vim.inspect(vim.api.nvim_get_runtime_file("queries/" .. lang .. "/highlights.scm", true)) .. ")")
  end
  print("Treesitter parsers match the locked plugin")
end

function M.setup()
  configure()
  vim.treesitter.query.add_predicate("dotfiles-mise?", function(_, _, source)
    return type(source) == "number"
      and require("config.mise").is_config(vim.api.nvim_buf_get_name(source)) or false
  end, { force = true })

  local ok, missing = pcall(pending)
  if not ok or #missing > 0 then
    -- Do not expose stale/partial parsers to the built-in highlighter.
    -- Keep Nvim's bundled parsers and ordinary syntax highlighting.
    vim.opt.runtimepath:remove(install_dir())
    vim.schedule(function()
      vim.notify("Treesitter parsers not synchronized; run mise -C ~/dotfiles run nvim:sync", vim.log.levels.WARN)
    end)
    return false
  end

  vim.treesitter.language.register("bash", "sh")
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("DotfilesTreesitter", { clear = true }),
    pattern = { "sh", "bash", "c", "cpp", "html", "json", "kdl", "python", "toml", "yaml", "lua", "markdown" },
    callback = function(event)
      -- Native indentation, folding and LSP semantic tokens are unchanged.
      local started, err = pcall(vim.treesitter.start, event.buf)
      if not started then
        vim.notify("Treesitter unavailable: " .. tostring(err), vim.log.levels.WARN)
      end
    end,
  })
  return true
end

return M
