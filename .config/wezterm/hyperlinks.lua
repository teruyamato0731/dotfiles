local wezterm = require("wezterm")

local M = {}

local URI_PREFIX = "wezterm-vscode:"

-- Split a target into a file path and an optional line/column suffix.
local function split_target(target)
    local path, location = target:match("^(.-)(:%d+:%d+)$")

    if not path then
        path, location = target:match("^(.-)(:%d+)$")
    end

    return path or target, location or ""
end

-- Resolve a file path relative to the current pane.
local function resolve_path(pane, path)
    if path:sub(1, 2) == "~/" then
        return wezterm.home_dir .. path:sub(2)
    end

    if path:sub(1, 1) == "/" then
        return path
    end

    local cwd = pane:get_current_working_dir()

    if not cwd or cwd.scheme ~= "file" then
        return nil
    end

    return cwd.file_path .. "/" .. path
end

-- Check whether the target file exists.
local function file_exists(path)
    local file = io.open(path, "r")

    if not file then
        return false
    end

    file:close()
    return true
end

-- Open a file hyperlink in VS Code.
local function open_uri(_, pane, uri)
    if uri:sub(1, #URI_PREFIX) ~= URI_PREFIX then
        return
    end

    local target = uri:sub(#URI_PREFIX + 1)
    local path, location = split_target(target)

    path = resolve_path(pane, path)

    if not path then
        wezterm.log_warn("Cannot resolve path: " .. target)
        return false
    end

    if not file_exists(path) then
        wezterm.log_warn("File not found: " .. path)
        return false
    end

    wezterm.background_child_process({
        "code",
        "--reuse-window",
        "--goto",
        path .. location,
    })

    return false
end

function M.apply_to_config(config)
    local rules = wezterm.default_hyperlink_rules()

    -- Relative and absolute paths with optional line/column numbers.
    table.insert(rules, {
        regex = [[(?:^|[\s"'(<\[{=])((?:~/|/|[\w.-]+/)(?:[\w.-]+/)*[\w.-]+\.[\w+-]+(?::\d+(?::\d+)?)?)]],
        format = URI_PREFIX .. "$1",
        highlight = 1,
    })

    -- Bare filenames with line/column numbers.
    table.insert(rules, {
        regex = [[(?:^|[\s"'(<\[{=])([\w.-]+\.[\w+-]+:\d+(?::\d+)?)]],
        format = URI_PREFIX .. "$1",
        highlight = 1,
    })

    config.hyperlink_rules = rules

    wezterm.on("open-uri", open_uri)
end

return M
