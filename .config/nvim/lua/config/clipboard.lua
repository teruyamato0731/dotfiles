local M = {}

local function present(value)
  return value ~= nil and value ~= ""
end

-- WezTerm supports OSC 52 writes but ignores clipboard reads. Do not
-- override native GUI providers or clipboard handling inside multiplexers.
-- An unknown terminal (including SSH without TERM_PROGRAM) uses Nvim's
-- native provider discovery instead of assuming OSC 52 support.
function M.use_osc52(env, executable)
  if env.TERM_PROGRAM ~= "WezTerm" or present(env.TMUX) or present(env.STY) then
    return false
  end
  local wayland = present(env.WAYLAND_DISPLAY)
    and ((executable("wl-copy") == 1 and executable("wl-paste") == 1)
      or (executable("waycopy") == 1 and executable("waypaste") == 1))
  local x11 = present(env.DISPLAY)
    and (executable("xsel") == 1 or executable("xclip") == 1)
  return not (wayland or x11)
end

function M.setup()
  -- Configure before any plugin initializes the clipboard provider.
  if vim.g.clipboard ~= nil or not M.use_osc52(vim.env, vim.fn.executable) then
    return
  end

  local osc52 = require("vim.ui.clipboard.osc52")
  local function no_read()
    -- Do not query a terminal that cannot answer, or return stale data.
    vim.notify("OSC 52 is copy-only here; paste with Ctrl-Shift-V in WezTerm.", vim.log.levels.WARN)
    return { {}, "v" }
  end

  vim.g.clipboard = {
    name = "WezTerm OSC 52 (copy-only)",
    copy = {
      ["+"] = osc52.copy("+"),
      ["*"] = osc52.copy("*"),
    },
    paste = {
      ["+"] = no_read,
      ["*"] = no_read,
    },
    cache_enabled = 0,
  }
end

return M
