local map = vim.keymap.set

map("n", "<leader>w", "<cmd>write<cr>", { desc = "Write file" })
map("n", "<C-s>", "<cmd>write<cr>", { desc = "Write file" })
map("n", "<leader>?", "<cmd>map<cr>", { desc = "Show keymaps" })

-- Explicit OS clipboard yanks; leave ordinary y/p and the unnamed register
-- untouched. Normal mode accepts a motion (Space y i w, Space y y).
map({ "n", "x" }, "<leader>y", '"+y', { desc = "Yank to system clipboard" })
map("n", "<leader>Y", '"+yy', { desc = "Yank line to system clipboard" })

map("n", "<leader>tt", require("config.terminal").open, { desc = "Open project terminal" })

-- Keep Ctrl-P, Insert-mode Ctrl-S, and the standard window/navigation keys.
