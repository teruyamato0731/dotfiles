vim.opt.background = "dark"

require("monokai-pro").setup({
  filter = "classic",
  transparent_background = false,
  terminal_colors = false,
  devicons = false,
  override_palette = function(filter)
    if filter ~= "classic" then
      return {}
    end

    return {
      background = "#232629",
      dark1 = "#202326",
      text = "#f8f8f2",
      accent6 = "#be84ff",
      dimmed3 = "#75715e",
    }
  end,
  override = function()
    local highlights = {
      ["@markup.strong.markdown_inline"] = { fg = "#f92672", bold = true },
      ["@markup.italic.markdown_inline"] = { fg = "#e42e70", italic = true },
      ["@markup.heading.markdown"] = { fg = "#fd971f", bold = true },
    }
    -- Classic defines the six heading levels separately, without bold.
    for level = 1, 6 do
      highlights["@markup.heading." .. level .. ".markdown"] = { fg = "#fd971f" }
    end
    return highlights
  end,
})

vim.cmd.colorscheme("monokai-pro-classic")
