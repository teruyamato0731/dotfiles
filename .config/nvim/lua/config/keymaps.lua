local map = vim.keymap.set

map("n", "<leader>w", "<cmd>write<cr>", { desc = "Write file" })
map("n", "<C-s>", "<cmd>write<cr>", { desc = "Write file" })
map("n", "<leader>?", "<cmd>map<cr>", { desc = "Show keymaps" })

-- Keep Ctrl-P, Insert-mode Ctrl-S, and the standard window/navigation keys.
