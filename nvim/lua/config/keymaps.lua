-- Global keymaps. Plugin keymaps are defined next to each plugin (see `keys = {...}`),
-- LSP keymaps in autocmds.lua. Press <Space> and wait to see everything (which-key),
-- or <Space>sk to fuzzy-search all keymaps.
local map = vim.keymap.set

-- Leaving insert mode: <Esc>, <C-[> (built in, works everywhere) or a quick `jk`.
map("i", "jk", "<Esc>", { desc = "Exit insert mode" })

-- Save from any mode
map({ "n", "i", "x", "s" }, "<C-s>", "<cmd>write<cr><esc>", { desc = "Save file" })

-- <Esc> in normal mode also clears search highlighting
map("n", "<Esc>", "<cmd>nohlsearch<cr><Esc>", { desc = "Clear search highlight" })

-- Windows. <C-h/j/k/l> (move) and <A-h/j/k/l> (resize) are in plugins/editor.lua (smart-splits),
-- so they also move between Zellij/tmux panes. <Space>w gives you every <C-w> command.
map("n", "<leader>-", "<C-w>s", { desc = "Split below" })
map("n", "<leader>|", "<C-w>v", { desc = "Split right" })

-- Buffers (open files)
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Previous buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>bb", "<cmd>edit #<cr>", { desc = "Switch to alternate buffer" })
map("n", "<leader>fn", "<cmd>enew<cr>", { desc = "New file" })

-- Keep the cursor centered while scrolling / jumping between search results
map("n", "<C-d>", "<C-d>zz", { desc = "Half page down (centered)" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half page up (centered)" })
map("n", "n", "nzzzv", { desc = "Next match (centered)" })
map("n", "N", "Nzzzv", { desc = "Previous match (centered)" })

-- VS Code-style selection: Shift+Up/Down selects whole lines and extends by line, Shift+Left/Right
-- selects characters. Then `y` (or <C-c>) copies, `d` cuts, `p` pastes over it. The Vim way to do
-- the same is `V` + j/k (lines) or `v` + h/l (characters).
map("n", "<S-Up>", "Vk", { desc = "Select line up" })
map("n", "<S-Down>", "Vj", { desc = "Select line down" })
map("n", "<S-Left>", "vh", { desc = "Select left" })
map("n", "<S-Right>", "vl", { desc = "Select right" })
map("i", "<S-Up>", "<Esc>Vk", { desc = "Select line up" })
map("i", "<S-Down>", "<Esc>Vj", { desc = "Select line down" })
map("x", "<S-Up>", "k", { desc = "Extend selection up" })
map("x", "<S-Down>", "j", { desc = "Extend selection down" })
map("x", "<S-Left>", "h", { desc = "Extend selection left" })
map("x", "<S-Right>", "l", { desc = "Extend selection right" })
map("x", "<C-c>", "y", { desc = "Copy selection" })

-- Visual mode: move selected lines, keep selection while indenting.
-- Tip: `P` (capital) in visual mode pastes over the selection WITHOUT overwriting your yank.
map("x", "J", ":move '>+1<cr>gv=gv", { desc = "Move selection down", silent = true })
map("x", "K", ":move '<-2<cr>gv=gv", { desc = "Move selection up", silent = true })
map("x", "<", "<gv", { desc = "Indent left" })
map("x", ">", ">gv", { desc = "Indent right" })

-- Diagnostics. `[d` / `]d` (prev/next) and `<C-w>d` (float) are built in.
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })

-- Run the current file, whatever the language: <Space>rf saves it and shows the output in a
-- floating terminal (`q` closes it). Projects with a build system: <Space>rr (tasks) instead.
local runners = {
  python = "python3 %s",
  lua = "nvim -l %s",
  sh = "bash %s",
  bash = "bash %s",
  zsh = "zsh %s",
  javascript = "node %s",
  typescript = "npx --yes tsx %s",
  go = "go run %s",
  ruby = "ruby %s",
  perl = "perl %s",
  php = "php %s",
  rust = "cargo run", -- runs the crate the file belongs to
  haskell = "runghc %s",
  ocaml = "ocaml %s",
  lean = "lean --run %s",
  c = "cc -std=c17 -Wall -g %s -o /tmp/nvim-run && /tmp/nvim-run",
  cpp = "c++ -std=c++20 -Wall -g %s -o /tmp/nvim-run && /tmp/nvim-run",
  cuda = "nvcc -g %s -o /tmp/nvim-run && /tmp/nvim-run",
}
map("n", "<leader>rf", function()
  local cmd = runners[vim.bo.filetype]
  if not cmd then
    vim.notify("No runner for filetype '" .. vim.bo.filetype .. "': add one in config/keymaps.lua", vim.log.levels.WARN)
    return
  end
  vim.cmd("update")
  cmd = cmd:format(vim.fn.shellescape(vim.fn.expand("%:p")))
  Snacks.terminal.open(cmd, {
    cwd = vim.fn.expand("%:p:h"),
    -- keep the output on screen after the program exits; `q` closes the window
    interactive = false,
    start_insert = false,
    auto_insert = false,
    auto_close = false,
    win = { position = "float" },
  })
end, { desc = "Run current file" })

-- Working with a coding agent (Claude Code, Codex, ...) running in another Zellij/tmux pane.
-- <Space>y copies references the agent understands: `src/app.py:42` or `src/app.py:40-55`
-- (relative to the git root, like the agent's own paths), the selected code, or diagnostics.
-- Paste them into the agent's prompt. Over SSH they still reach your laptop's clipboard (OSC 52).
local function rel_path(buf)
  local file = vim.api.nvim_buf_get_name(buf)
  local root = vim.fs.root(buf, ".git") or vim.fn.getcwd()
  return vim.fs.relpath(root, file) or vim.fn.fnamemodify(file, ":~")
end

-- Line range: the selection in visual mode (then leaves it), else the cursor line.
local function line_range()
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  if vim.fn.mode():find("^[vV\22]") then
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  else
    a = b
  end
  return math.min(a, b), math.max(a, b)
end

local function lines_suffix(s, e)
  return s == e and (":" .. s) or (":%d-%d"):format(s, e)
end

local function copy(text, what)
  vim.fn.setreg('"', text) -- `p` pastes it even without a system clipboard
  pcall(vim.fn.setreg, "+", text)
  vim.notify(what, vim.log.levels.INFO, { title = "Copied" })
end

map({ "n", "x" }, "<leader>yp", function()
  local s, e = line_range()
  local ref = rel_path(0) .. lines_suffix(s, e)
  copy(ref, ref)
end, { desc = "Copy path:line (for agents)" })

map({ "n", "x" }, "<leader>yP", function()
  local s, e = line_range()
  local ref = vim.api.nvim_buf_get_name(0) .. lines_suffix(s, e)
  copy(ref, ref)
end, { desc = "Copy absolute path:line" })

map({ "n", "x" }, "<leader>yc", function()
  local s, e = line_range()
  local code = table.concat(vim.api.nvim_buf_get_lines(0, s - 1, e, false), "\n")
  local ref = rel_path(0) .. lines_suffix(s, e)
  copy(("%s\n```%s\n%s\n```\n"):format(ref, vim.bo.filetype, code), ref .. " (as a code block)")
end, { desc = "Copy code with path:lines (for agents)" })

map({ "n", "x" }, "<leader>yd", function()
  local s, e = line_range()
  local out = {}
  for _, d in ipairs(vim.diagnostic.get(0)) do
    if d.lnum + 1 >= s and d.lnum + 1 <= e then
      local sev = vim.diagnostic.severity[d.severity]:lower()
      local src = d.source and (" [" .. d.source .. "]") or ""
      out[#out + 1] = ("%s:%d:%d: %s%s: %s"):format(rel_path(0), d.lnum + 1, d.col + 1, sev, src, d.message)
    end
  end
  if #out == 0 then
    vim.notify("No diagnostics on these lines", vim.log.levels.WARN)
    return
  end
  copy(table.concat(out, "\n"), #out .. " diagnostic(s)")
end, { desc = "Copy diagnostics with path:line (for agents)" })

-- `ZR` restarts Neovim and reopens your windows and buffers: use it after changing the config
-- (or after an agent did). Built in from Neovim 0.13; this adds the same for 0.12, where
-- :restart doesn't keep the session by itself. Restarting ends :terminal jobs, so run agents in a
-- Zellij/tmux pane rather than in <C-/>.
if vim.fn.has("nvim-0.13") == 0 then
  map("n", "ZR", function()
    local session = vim.fn.stdpath("state") .. "/restart-session.vim"
    vim.cmd("mksession! " .. vim.fn.fnameescape(session))
    vim.cmd("restart source " .. vim.fn.fnameescape(session))
  end, { desc = "Restart Neovim (keep windows)" })
end

-- Misc
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit all" })
map("n", "<leader>l", "<cmd>Lazy<cr>", { desc = "Plugin manager (Lazy)" })
map("n", "<leader>cm", "<cmd>Mason<cr>", { desc = "Tool installer (Mason)" })
