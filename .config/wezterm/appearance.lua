local wezterm = require("wezterm")

local M = {}

function M.apply_to_config(config)
  -- ---------------------------------------------------------------------------
  -- Font
  -- ---------------------------------------------------------------------------

  config.font = wezterm.font_with_fallback({
    {
      family = "Moralerspace Neon HW",
      weight = "Regular",
    },
  })

  config.font_size = 12.0
  config.line_height = 1.1

  -- ---------------------------------------------------------------------------
  -- Appearance
  -- ---------------------------------------------------------------------------

  config.color_scheme = "Humanoid dark (base16)"

  config.colors = {
    split = "#89b4fa",
    scrollbar_thumb = "#7f849c",
  }

  config.inactive_pane_hsb = {
    saturation = 0.8,
    brightness = 0.6,
  }

  config.window_background_opacity = 1.0

  config.window_padding = {
    left = 8,
    right = 12,
    top = 8,
    bottom = 8,
  }

  config.enable_scroll_bar = true
  config.window_close_confirmation = "NeverPrompt"

  config.use_fancy_tab_bar = true
  config.tab_bar_at_bottom = false

  -- ---------------------------------------------------------------------------
  -- Cursor
  -- ---------------------------------------------------------------------------

  config.default_cursor_style = "SteadyBlock"
  config.cursor_blink_rate = 0
end

return M
