local M = {}

-- Match config filenames recognized by mise v2026.11.1.
function M.is_config(path)
  if path == "" then
    return false
  end
  local name = vim.fs.basename(path)
  local stem = name:match("^%.?(.-)%.toml$")
  if not stem then
    return false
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
    return true
  end
  return false
end

return M
