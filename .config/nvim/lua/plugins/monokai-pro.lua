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
      background = "#222222",
      text = "#f8f8f2",
      accent6 = "#be84ff",
      dimmed3 = "#75715e",
    }
  end,
})

vim.cmd.colorscheme("monokai-pro-classic")
