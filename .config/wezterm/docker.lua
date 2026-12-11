local wezterm = require("wezterm")
local act = wezterm.action

local M = {}

local docker_shell = require("docker_shell")

local function error_message(err)
  if type(err) ~= "string" then
    return "unknown error"
  end

  local message = err:match("^%s*(.-)%s*$")
  return message ~= "" and message or "unknown error"
end

local function basename(path)
  return path:match("([^/]+)/?$") or path
end

local function absolute_path(path)
  if type(path) == "string" and path:sub(1, 1) == "/" then
    return path
  end
end

local function decode_json(value)
  if not value or value == "" then
    return nil
  end

  local success, decoded = pcall(wezterm.json_parse, value)
  if success then
    return decoded
  end
end

local function merge_metadata(metadata)
  if type(metadata) ~= "table" then
    return {}
  end

  if metadata[1] == nil then
    return metadata
  end

  local merged = {}
  for _, entry in ipairs(metadata) do
    if type(entry) == "table" then
      for key, value in pairs(entry) do
        merged[key] = value
      end
    end
  end

  return merged
end

-- Resolve the workspace and remote user from Dev Container labels or mounts.
local function devcontainer_info(container)
  local labels = (container.Config or {}).Labels or {}
  local local_folder = labels["devcontainer.local_folder"]
  if not local_folder then
    return nil
  end

  local metadata = merge_metadata(decode_json(labels["devcontainer.metadata"]))

  local cwd = absolute_path(metadata.workspaceFolder)
  if not cwd then
    for _, mount in ipairs(container.Mounts or {}) do
      if mount.Source == local_folder then
        cwd = absolute_path(mount.Destination)
        break
      end
    end
  end

  return {
    cwd = cwd,
    name = basename(local_folder),
    user = type(metadata.remoteUser) == "string" and metadata.remoteUser or nil,
  }
end

local function describe(container)
  local config = container.Config or {}
  local labels = config.Labels or {}
  local name = (container.Name or container.Id):gsub("^/", "")
  local devcontainer = devcontainer_info(container)
  local cwd = (devcontainer and devcontainer.cwd) or absolute_path(config.WorkingDir) or "/"
  local label
  local tab_context

  if devcontainer then
    tab_context = devcontainer.name
    label = "Dev Container: " .. tab_context
  elseif labels["com.docker.compose.project"] and labels["com.docker.compose.service"] then
    tab_context = labels["com.docker.compose.project"] .. "/" .. labels["com.docker.compose.service"]
    label = "Compose: " .. tab_context
  else
    tab_context = name
    label = "Docker: " .. name .. " (" .. (config.Image or "unknown") .. ")"
  end

  return {
    cwd = cwd,
    id = container.Id,
    label = label,
    tab_context = tab_context,
    user = devcontainer and devcontainer.user,
  }
end

-- Inspect running containers in one Docker CLI invocation after listing IDs.
local function list_containers()
  local success, stdout, stderr = wezterm.run_child_process({
    "docker",
    "container",
    "ls",
    "-q",
  })
  if not success then
    wezterm.log_warn("Could not list Docker containers: " .. (stderr or "unknown error"))
    return nil, stderr
  end

  local inspect = { "docker", "container", "inspect" }
  for _, id in ipairs(wezterm.split_by_newlines(stdout)) do
    if id ~= "" then
      table.insert(inspect, id)
    end
  end

  if #inspect == 3 then
    return {}
  end

  success, stdout, stderr = wezterm.run_child_process(inspect)
  if not success then
    wezterm.log_warn("Could not inspect Docker containers: " .. (stderr or "unknown error"))
    return nil, stderr
  end

  local containers = decode_json(stdout)
  if type(containers) ~= "table" then
    wezterm.log_warn("Could not parse Docker container metadata")
    return nil, "Could not parse Docker container metadata"
  end

  local result = {}
  for _, container in ipairs(containers) do
    if container.State and container.State.Running then
      table.insert(result, describe(container))
    end
  end

  table.sort(result, function(left, right)
    return left.label < right.label
  end)

  return result
end

local function notify(window, message)
  window:toast_notification("Docker", message, 4000)
end

local function spawn_tab(window, pane, container, shell_command)
  window:perform_action(
    act.SpawnCommandInNewTab({
      args = docker_shell.command(container, shell_command),
      domain = { DomainName = "local" },
    }),
    pane
  )
end

local function split(window, pane, container, split_action)
  window:perform_action(
    split_action({
      args = docker_shell.command(container),
      domain = { DomainName = "local" },
    }),
    pane
  )
end

-- A pane without the OSC user variable is not managed by this module.
local function container_for(pane)
  local id = pane:get_user_vars()[docker_shell.container_var]
  if type(id) ~= "string" or id == "" then
    return nil
  end

  local success, stdout, stderr = wezterm.run_child_process({
    "docker",
    "container",
    "inspect",
    id,
  })
  if not success then
    return nil, stderr
  end

  local containers = decode_json(stdout)
  local container = type(containers) == "table" and containers[1] or nil
  if not container or not (container.State or {}).Running then
    return nil, "コンテナは停止しています"
  end

  return describe(container)
end

function M.select(window, pane)
  local containers, err = list_containers()
  if not containers then
    notify(window, "一覧を取得できません: " .. error_message(err))
    return
  end

  if #containers == 0 then
    notify(window, "実行中のコンテナはありません")
    return
  end

  local choices = {}
  local by_id = {}
  for _, container in ipairs(containers) do
    by_id[container.id] = container
    table.insert(choices, {
      id = container.id,
      label = container.label,
    })
  end

  window:perform_action(
    act.InputSelector({
      action = wezterm.action_callback(function(inner_window, inner_pane, id)
        if id and by_id[id] then
          spawn_tab(inner_window, inner_pane, by_id[id])
        end
      end),
      choices = choices,
      fuzzy = true,
      title = "Docker containers",
    }),
    pane
  )
end

-- Reuse the container when present; report stale container IDs instead of
-- silently falling back to a local shell.
local function with_container(window, pane, container_action, local_action)
  local container, err = container_for(pane)
  if container then
    container_action(window, pane, container)
  elseif err then
    notify(window, "コンテナを取得できません: " .. error_message(err))
  else
    window:perform_action(local_action, pane)
  end
end

function M.spawn_tab(window, pane)
  with_container(window, pane, spawn_tab, act.SpawnTab("CurrentPaneDomain"))
end

function M.lazygit(window, pane)
  with_container(window, pane, function(w, p, container)
    spawn_tab(w, p, container, "exec lazygit")
  end, act.SpawnCommandInNewTab({ args = { "lazygit" } }))
end

function M.split_horizontal(window, pane)
  with_container(window, pane, function(w, p, container)
    split(w, p, container, act.SplitHorizontal)
  end, act.SplitHorizontal({ domain = "CurrentPaneDomain" }))
end

function M.split_vertical(window, pane)
  with_container(window, pane, function(w, p, container)
    split(w, p, container, act.SplitVertical)
  end, act.SplitVertical({ domain = "CurrentPaneDomain" }))
end

return M
