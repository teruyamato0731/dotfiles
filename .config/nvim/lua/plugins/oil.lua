local oil = require("oil")

oil.setup({
  default_file_explorer = true,
  columns = {},
  delete_to_trash = false,
  skip_confirm_for_simple_edits = false,
  prompt_save_on_select_new_entry = true,
  keymaps = {
    -- Do not shadow native Ctrl-P or our Normal-mode save shortcut.
    ["<C-p>"] = false,
    ["<C-s>"] = false,
    ["gP"] = "actions.preview",
    ["gS"] = { "actions.select", opts = { vertical = true } },
  },
})

vim.keymap.set("n", "<leader>e", function()
  oil.open()
end, { desc = "Explore current file directory" })
