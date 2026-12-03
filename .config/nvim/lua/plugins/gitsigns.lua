local gs = require("gitsigns")

gs.setup({
  signcolumn = true,
  current_line_blame = false,
  attach_to_untracked = false,
  on_attach = function(bufnr)
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
    end

    -- Keep the native diff-mode motions in diff windows.
    map("]c", function()
      if vim.wo.diff then
        vim.cmd.normal({ "]c", bang = true })
      else
        gs.nav_hunk("next")
      end
    end, "Next change")
    map("[c", function()
      if vim.wo.diff then
        vim.cmd.normal({ "[c", bang = true })
      else
        gs.nav_hunk("prev")
      end
    end, "Previous change")

    map("<leader>gp", gs.preview_hunk, "Preview hunk")
    map("<leader>gb", function()
      gs.blame_line({ full = true })
    end, "Blame line")
    map("<leader>gd", gs.diffthis, "Diff against index")
    map("<leader>gs", gs.stage_hunk, "Stage or unstage hunk")
    -- Resetting tracked content is deliberately not mapped.
  end,
})
