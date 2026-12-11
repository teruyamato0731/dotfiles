local wezterm = require("wezterm")

local applications = {
  nvim = true,
  codex = true,
  edit = true,
  yazi = true,
  lazygit = true,
}

local function basename(path)
  return path:match("([^/]+)/?$") or path
end

local function directory_name(cwd)
  if not cwd or cwd.scheme ~= "file" then
    return nil
  end

  local path = cwd.file_path
  if not path or path == "" then
    return nil
  end

  path = path:gsub("/+$", "")
  if path == "" then
    return "/"
  elseif path == wezterm.home_dir then
    return "~"
  end
  return basename(path)
end

local function tab_title(tab)
  if tab.tab_title and tab.tab_title ~= "" then
    return tab.tab_title
  end

  local pane = tab.active_pane
  local vars = pane.user_vars
  local docker = vars.wezterm_docker_container and vars.wezterm_docker_container ~= ""
  local title = vars.dotfiles_tab_context

  -- Docker exec panes are local panes, so their cwd may be on the host.
  if (not title or title == "") and not docker then
    title = directory_name(pane.current_working_dir)
  end
  if not title or title == "" then
    title = pane.title
  end
  if not title or title == "" then
    title = docker and "Docker" or "Terminal"
  end

  local suffix
  if docker then
    suffix = "Docker"
  else
    local process = basename(pane.foreground_process_name or "")
    if applications[process] then
      suffix = process
    end
  end

  if suffix and suffix ~= title then
    title = title .. " · " .. suffix
  end
  return title
end

wezterm.on("format-tab-title", function(tab)
  return string.format("%d: %s", tab.tab_index + 1, tab_title(tab))
end)
