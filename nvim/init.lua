-- Neovim config. ~/.config/nvim is a symlink to ~/dotfiles/nvim; see README "Neovim".
-- Neovim's defaults already cover vim-sensible, nerdcommenter (gc), most of
-- vim-unimpaired ([q ]q [b ]b ...), and visual-mode * / #.

vim.g.mapleader = " "

-- -- disable mouse, but FYI, shift-select will do copy
-- init.lua
vim.opt.mouse = ""
-- init.vim
-- set mouse=

-- nvim-tree replaces netrw
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
-- after/plugin/herdr-nav.lua owns <C-h/j/k/l>; it calls TmuxNavigate* inside tmux
vim.g.tmux_navigator_no_mappings = 1

vim.opt.shada = "!,'100,<500,s10,h"
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.softtabstop = 2
vim.opt.swapfile = false
vim.opt.ignorecase = true
vim.opt.splitbelow = true
vim.opt.splitright = true
vim.opt.undofile = true

-- clear highlight
vim.keymap.set("n", "<CR>", "<Cmd>noh<CR>")
-- repeat last command
vim.keymap.set("n", "<Leader>;", "@:")
-- splits
vim.keymap.set("n", "<Leader>sh", "<Cmd>sp<CR>")
vim.keymap.set("n", "<Leader>sv", "<Cmd>vsp<CR>")
-- Ctrl+r: replace visually selected text
vim.keymap.set("x", "<C-r>", [["hy:%s/<C-r>h//gc<Left><Left><Left>]])

-- remember spot in buffer
vim.api.nvim_create_autocmd("BufLeave", {
  callback = function() vim.b.winview = vim.fn.winsaveview() end,
})
vim.api.nvim_create_autocmd("BufEnter", {
  callback = function()
    if vim.b.winview then vim.fn.winrestview(vim.b.winview) end
  end,
})

-- plugins (versions pinned in nvim-pack-lock.json; update with :lua vim.pack.update())
local gh = function(x) return "https://github.com/" .. x end
vim.pack.add({
  gh("tpope/vim-surround"),
  gh("tpope/vim-repeat"),
  gh("tpope/vim-abolish"),
  gh("tpope/vim-fugitive"),
  gh("christoomey/vim-tmux-navigator"),
  gh("nvim-tree/nvim-tree.lua"),
  gh("ibhagwan/fzf-lua"),
  gh("nvim-lualine/lualine.nvim"),
})

-- nvim-tree; no Nerd Font, so ASCII folder markers and no icon glyphs
require("nvim-tree").setup({
  renderer = {
    add_trailing = true,
    icons = {
      show = { file = false, folder = false, git = false, diagnostics = false, bookmarks = false },
      glyphs = { folder = { arrow_closed = "+", arrow_open = "-" } },
    },
  },
})
vim.keymap.set("n", "<Leader>nt", "<Cmd>NvimTreeToggle<CR>")
vim.keymap.set("n", "<Leader>nf", "<Cmd>NvimTreeFindFile<CR>")

-- fzf-lua (uses the system fzf and rg)
require("fzf-lua").setup({ defaults = { file_icons = false } })
vim.keymap.set("n", "<C-p>", "<Cmd>FzfLua files<CR>", { silent = true })

-- lualine; buffer list in the tabline (real tabpages on the right). No Nerd
-- Font, so plain separators: the defaults are Powerline glyphs.
require("lualine").setup({
  options = {
    icons_enabled = false,
    component_separators = "|",
    section_separators = "",
  },
  tabline = {
    lualine_a = {
      {
        "buffers",
        -- every name gets a one-column slot; ">" fills it for the current
        -- buffer, so switching buffers never shifts the text
        padding = { left = 1, right = 0 },
        component_separators = { left = "", right = "" },
        symbols = { alternate_file = "" },
        fmt = function(name, buf)
          return (buf:is_current() and ">" or " ") .. name
        end,
      },
    },
    lualine_z = { "tabs" },
  },
})
