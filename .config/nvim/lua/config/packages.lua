local M = {}

M.specs = {
  {
    name = "monokai-pro.nvim",
    src = "https://github.com/loctvl842/monokai-pro.nvim",
    version = "a68e38b8e55d69a215d0f02598900a79c356da9d",
  },
  {
    name = "which-key.nvim",
    src = "https://github.com/folke/which-key.nvim",
    version = "v3.17.0",
  },
  {
    name = "fzf-lua",
    src = "https://github.com/ibhagwan/fzf-lua",
    version = "a3b5e6bebcc604d0286fffa1c4eb05b066a2a198",
  },
  {
    name = "oil.nvim",
    src = "https://github.com/stevearc/oil.nvim",
    version = "v2.16.0",
  },
  {
    name = "gitsigns.nvim",
    src = "https://github.com/lewis6991/gitsigns.nvim",
    version = "v2.1.0",
  },
  {
    name = "lualine.nvim",
    src = "https://github.com/nvim-lualine/lualine.nvim",
    version = "221ce6b2d999187044529f49da6554a92f740a96",
  },
  {
    name = "nvim-lspconfig",
    src = "https://github.com/neovim/nvim-lspconfig",
    version = "v2.13.0",
  },
  {
    name = "nvim-treesitter",
    src = "https://github.com/nvim-treesitter/nvim-treesitter",
    version = "52773f0d13a0c11d0c3ef33c14ab6ecc1c17148b",
  },
}

local function lock_path()
  return vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
end

local function package_dir()
  return vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt")
end

-- Inspect the lockfile before invoking vim.pack: its first API call may
-- repair the lockfile, install missing entries, or remove invalid paths.
local function read_lock()
  local lock = vim.json.decode(table.concat(vim.fn.readfile(lock_path()), "\n"))
  assert(type(lock.plugins) == "table", "Invalid nvim-pack-lock.json")
  local expected = {}
  for _, spec in ipairs(M.specs) do
    local entry = lock.plugins[spec.name]
    assert(type(entry) == "table", "Missing lock entry: " .. spec.name)
    assert(entry.src == spec.src, "Source mismatch: " .. spec.name)
    assert(entry.version == ("'%s'"):format(spec.version), "Version mismatch: " .. spec.name)
    assert(type(entry.rev) == "string" and #entry.rev == 40 and entry.rev:match("^%x+$"),
      "Invalid locked revision: " .. spec.name)
    expected[spec.name] = true
  end
  for name in pairs(lock.plugins) do
    assert(expected[name], "Unexpected lock entry: " .. name)
  end
  return lock.plugins
end

local function git(path, args)
  local env = vim.fn.environ()
  env.GIT_DIR = nil
  env.GIT_WORK_TREE = nil
  env.GIT_OPTIONAL_LOCKS = "0"
  local cmd = vim.list_extend({ "git", "-C", path }, args)
  local result = vim.system(cmd, { text = true, env = env, clear_env = true }):wait()
  assert(result.code == 0, vim.trim(result.stderr or "") .. " (git: " .. path .. ")")
  return vim.trim(result.stdout or "")
end

-- No network operations here. Refuse unmanaged entries rather than letting
-- vim.pack repair, delete, or adopt an existing user's package directory.
local function inspect(locked, allow_missing, check_dirty)
  local dir = package_dir()
  local pending = {}
  local root = vim.uv.fs_stat(dir)
  if root then
    assert(root.type == "directory", "Invalid vim.pack directory: " .. dir)
    for name, kind in vim.fs.dir(dir) do
      assert(locked[name] and kind == "directory", "Unmanaged package: " .. name)
    end
  end
  for _, spec in ipairs(M.specs) do
    local path = vim.fs.joinpath(dir, spec.name)
    local entry = locked[spec.name]
    if not vim.uv.fs_lstat(path) then
      assert(allow_missing, "Missing plugin: " .. spec.name)
    else
      assert(vim.uv.fs_stat(vim.fs.joinpath(path, ".git")), "Not a Git checkout: " .. path)
      local origin = git(path, { "config", "--local", "--get", "remote.origin.url" })
      assert(origin == entry.src, "Unexpected Git origin: " .. spec.name)
      if check_dirty then
        assert(git(path, { "status", "--porcelain", "--untracked-files=no" }) == "",
          "Modified plugin checkout: " .. spec.name)
      end
      if git(path, { "rev-parse", "--verify", "HEAD" }) ~= entry.rev then
        assert(allow_missing, "Plugin revision differs from lock: " .. spec.name)
        pending[#pending + 1] = spec.name
      end
    end
  end
  return pending
end

function M.load()
  local ok, err = pcall(function()
    inspect(read_lock(), false, false)
  end)
  if not ok then
    vim.schedule(function()
      vim.notify("Neovim plugins not loaded: " .. tostring(err)
        .. "\nRun mise -C ~/dotfiles run nvim:sync or see docs/nvim.md.", vim.log.levels.WARN)
    end)
    return false
  end

  -- All entries are installed at the locked revision. No fetch or repair.
  vim.pack.add(M.specs, { confirm = false })
  return true
end

function M.sync()
  local locked = read_lock()
  local pending = inspect(locked, true, true)
  local path = lock_path()
  local original = vim.fn.readfile(path, "b")

  local ok, err = xpcall(function()
    vim.pack.add(M.specs, { confirm = false, load = false })
    if #pending > 0 then
      vim.pack.update(pending, { target = "lockfile", force = true })
    end
    -- vim.pack.get().rev is lock metadata, not a Git HEAD verification.
    inspect(locked, false, false)
    assert(vim.deep_equal(read_lock(), locked), "Plugin synchronization changed the lock")
  end, debug.traceback)

  -- vim.pack may rewrite its lock during install, even on a failed clone.
  -- Sync never updates the committed lock, including its formatting.
  if not vim.deep_equal(vim.fn.readfile(path, "b"), original) then
    assert(vim.fn.writefile(original, path, "b") == 0, "Could not restore the lockfile")
  end
  assert(ok, err)
end

return M
