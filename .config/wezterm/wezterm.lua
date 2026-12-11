local wezterm = require("wezterm")
local mux = wezterm.mux

local config = wezterm.config_builder()

config.initial_cols = 150
config.initial_rows = 40

-- Avoid inheriting an SSH agent socket that may expire in Dev Containers.
config.mux_enable_ssh_agent = false

wezterm.on("gui-startup", function(cmd)
  local _, _, window = mux.spawn_window(cmd or {})
  window:gui_window():maximize()
end)

require("appearance").apply_to_config(config)

-- The custom formatter supplies a one-based tab number.
config.show_tab_index_in_tab_bar = false
require("tab_title")

-- ---------------------------------------------------------------------------
-- Terminal behavior
-- ---------------------------------------------------------------------------

config.scrollback_lines = 100000
config.audible_bell = "Disabled"

-- Keep the default TERM (xterm-256color) and enable the Kitty keyboard protocol.
config.enable_kitty_keyboard = true

-- ---------------------------------------------------------------------------
-- Input and hyperlinks
-- ---------------------------------------------------------------------------

config.keys = require("keybindings")
require("hyperlinks").apply_to_config(config)

return config
