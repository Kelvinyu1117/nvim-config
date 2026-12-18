-- Git: change signs in the gutter + hunk actions (gitsigns), side-by-side diffs (diffview).
-- Lazygit (<Space>gg) is provided by snacks.nvim; install the `lazygit` binary.
return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      on_attach = function(bufnr)
        local gs = require("gitsigns")
        local function map(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
        end
        map("n", "]h", function()
          if vim.wo.diff then
            vim.cmd.normal({ "]c", bang = true })
          else
            gs.nav_hunk("next")
          end
        end, "Next git hunk")
        map("n", "[h", function()
          if vim.wo.diff then
            vim.cmd.normal({ "[c", bang = true })
          else
            gs.nav_hunk("prev")
          end
        end, "Previous git hunk")
        map({ "n", "x" }, "<leader>ghs", ":Gitsigns stage_hunk<cr>", "Stage/unstage hunk")
        map({ "n", "x" }, "<leader>ghr", ":Gitsigns reset_hunk<cr>", "Reset hunk")
        map("n", "<leader>ghS", gs.stage_buffer, "Stage buffer")
        map("n", "<leader>ghR", gs.reset_buffer, "Reset buffer")
        map("n", "<leader>ghp", gs.preview_hunk_inline, "Preview hunk")
        map("n", "<leader>gb", function()
          gs.blame_line({ full = true })
        end, "Blame line")
        map("n", "<leader>gA", gs.blame, "Blame buffer")
        map({ "o", "x" }, "ih", ":<C-u>Gitsigns select_hunk<cr>", "Inner git hunk")
      end,
    },
  },

  {
    "sindrets/diffview.nvim",
    cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory" },
    keys = {
      { "<leader>gd", "<cmd>DiffviewOpen<cr>", desc = "Diff view (working tree)" },
      { "<leader>gD", "<cmd>DiffviewClose<cr>", desc = "Close diff view" },
      { "<leader>gF", "<cmd>DiffviewFileHistory %<cr>", desc = "File history (diffview)" },
      -- Review a whole branch, e.g. an agent's work: everything that changed since it forked
      -- from the default branch, commits and uncommitted edits together.
      {
        "<leader>gR",
        function()
          local function git(args)
            local r = vim.system(vim.list_extend({ "git" }, args), { text = true }):wait()
            return r.code == 0 and vim.trim(r.stdout) or nil
          end
          local bases = { "origin/main", "origin/master", "main", "master" }
          local default = git({ "rev-parse", "--abbrev-ref", "origin/HEAD" }) -- set by `git clone`
          if default then
            table.insert(bases, 1, default)
          end
          for _, base in ipairs(bases) do
            local fork = git({ "merge-base", "HEAD", base })
            if fork then
              vim.notify("Changes since " .. base, vim.log.levels.INFO, { title = "Diffview" })
              return vim.cmd("DiffviewOpen " .. fork)
            end
          end
          vim.notify("No main/master branch found; try :DiffviewOpen <branch>", vim.log.levels.WARN)
        end,
        desc = "Review branch vs main (diffview)",
      },
    },
  },
}
