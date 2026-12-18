local function augroup(name)
  return vim.api.nvim_create_augroup("user_" .. name, { clear = true })
end

-- Briefly highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function()
    vim.hl.on_yank()
  end,
})

-- Reload files changed outside of Neovim (git checkout/rebase, a script in another pane). Neovim 0.13+
-- watches open files and reloads them by itself; on 0.12 FocusGained alone isn't enough, since
-- inside Zellij/tmux moving between panes doesn't always reach Neovim as a focus event. So also
-- check when you enter a buffer or pause (CursorHold, after 'updatetime').
-- Unmodified buffers reload silently ('autoread' is on by default); if you have unsaved edits to a
-- file that also changed on disk, Neovim asks which version to keep.
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave", "BufEnter", "CursorHold" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" and vim.fn.getcmdwintype() == "" then
      vim.cmd("checktime")
    end
  end,
})
vim.api.nvim_create_autocmd("FileChangedShellPost", {
  group = augroup("checktime_notify"),
  callback = function(ev)
    vim.notify("Reloaded " .. vim.fn.fnamemodify(ev.file, ":~:."), vim.log.levels.INFO, { title = "Changed on disk" })
  end,
})

-- Equalize splits when the terminal is resized
vim.api.nvim_create_autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. tab)
  end,
})

-- Reopen files at the last cursor position
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_position"),
  callback = function(ev)
    if vim.bo[ev.buf].filetype == "gitcommit" or vim.b[ev.buf].last_pos_restored then
      return
    end
    vim.b[ev.buf].last_pos_restored = true
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Close helper windows with `q`
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "checkhealth", "help", "lspinfo", "man", "qf", "notify", "startuptime",
    "neotest-output", "neotest-output-panel", "neotest-summary", "dap-float", "grug-far",
  },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true, desc = "Close window" })
  end,
})

-- Wrap and spell-check prose
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("prose"),
  pattern = { "gitcommit", "markdown", "text" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

-- Keep the indentation in sync with the formatter: guess-indent.nvim (plugins/editor.lua) reads
-- it from the file when you open it. Formatting can change it (a new file, or a project whose
-- formatter disagrees with the file), so read it again from the formatted text after each save.
vim.api.nvim_create_autocmd("BufWritePost", {
  group = augroup("indent_after_format"),
  callback = function(ev)
    local ok, guess = pcall(require, "guess-indent")
    if ok then
      guess.set_from_buffer(ev.buf, true, true) -- respects .editorconfig and excluded buffers
    end
  end,
})

-- Create missing parent directories when saving a new file
vim.api.nvim_create_autocmd("BufWritePre", {
  group = augroup("auto_mkdir"),
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then
      return -- skip URLs like oil:// or scp://
    end
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

-- LSP: keymaps and features when a language server attaches to a buffer.
--
-- Built-in Neovim defaults (no config needed, same on every machine):
--   K    hover docs          grn  rename            gra  code action
--   grr  references          gri  implementation    grt  type definition
--   gO   document symbols    [d ]d  prev/next diagnostic
-- Below we route the "goto" ones through fzf-lua for a previewable list, and add a few extras.
vim.api.nvim_create_autocmd("LspAttach", {
  group = augroup("lsp_attach"),
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    local function map(lhs, rhs, desc, mode)
      vim.keymap.set(mode or "n", lhs, rhs, { buffer = ev.buf, desc = "LSP: " .. desc })
    end
    local function fzf(picker)
      return function()
        require("fzf-lua")[picker]({ jump1 = true })
      end
    end

    map("gd", fzf("lsp_definitions"), "Goto definition")
    map("gD", vim.lsp.buf.declaration, "Goto declaration")
    map("grr", fzf("lsp_references"), "References")
    map("gri", fzf("lsp_implementations"), "Goto implementation")
    map("grt", fzf("lsp_typedefs"), "Goto type definition")

    -- Same actions under the <Space>c "code" group for discoverability
    map("<leader>ca", vim.lsp.buf.code_action, "Code action", { "n", "x" })
    map("<leader>cr", vim.lsp.buf.rename, "Rename symbol")

    if client and client:supports_method("textDocument/inlayHint") then
      vim.lsp.inlay_hint.enable(true, { bufnr = ev.buf }) -- toggle with <Space>uh
    end
  end,
})
