-- Source the original vim config file until it's been migrated to lua
vim.cmd("source ~/.nvimrc")

-- Persist undo history per file in ~/.local/state/nvim/undo, so buffer contents
-- stay recoverable (via g+/redo) even after the file is deleted or nvim restarts
vim.opt.undofile = true

-- Persist yank registers in shada; the default <50 silently skips registers
-- with more than 50 lines, which loses big yanks across sessions
vim.opt.shada = "!,'100,<10000,s10,h,r/tmp/,r/private/"

-- Plugins required here are loaded from the lua folder
require("plugins")
require("econfig")
require("filetypes")
require("functions")
require("plugin-configs.treesitter-highlighting")
require("plugin-configs.treesitter-custom-parsers")

-- dotnetup owns the .NET SDKs (see ~/.config/fish/conf.d/dotnetup.fish), but
-- nvim inherits whatever environment started it: a long-lived tmux server or a
-- shell whose startup files put /opt/homebrew first makes a bare `dotnet`
-- resolve to Homebrew's muxer, which only knows its own SDKs. SDK-pinned repos
-- then fail restore with "A compatible .NET SDK was not found" even though
-- DOTNET_ROOT points at dotnetup. Pin the muxer for everything nvim spawns:
-- :! commands, LSP servers, and the sidecars and MSBuild processes below them.
vim.env.DOTNET_ROOT = "/Users/nozzlegear/Library/Application Support/dotnetup/dotnet"
vim.env.DOTNET_HOST_PATH = vim.env.DOTNET_ROOT .. "/dotnet"
do
    local path = vim.split(vim.env.PATH or "", ":", { plain = true })
    for _, dir in ipairs({ "/Users/nozzlegear/.dotnetup", vim.env.DOTNET_ROOT }) do
        for i = #path, 1, -1 do
            if path[i] == dir then
                table.remove(path, i)
            end
        end
        table.insert(path, 1, dir)
    end
    vim.env.PATH = table.concat(path, ":")
end

require("lspconfigs")
require("autocmds")
require("keybinds")

require('pqf').setup()

require("catppuccin").setup()
vim.cmd.colorscheme "catppuccin"

-- ###
-- Custom keybindings
-- ###

-- Functional wrapper for mapping custom keybindings
function map(mode, lhs, rhs, opts)
    local options = { noremap = true }
    if opts then
        options = vim.tbl_extend("force", options, opts)
    end
    vim.keymap.set(mode, lhs, rhs, options)
end

-- set termguicolors to enable highlight groups
--vim.opt.termguicolors = true

-- ###
-- Set up nvim-cmp
-- ###

local cmp = require'cmp'

cmp.setup({
    snippet = {
        expand = function(args)
            vim.fn["vsnip#anonymous"](args.body)
        end,
    },
    window = {

    },
    mapping = cmp.mapping.preset.insert({
        ['<C-b>'] = cmp.mapping.scroll_docs(-4),
        ['<C-f>'] = cmp.mapping.scroll_docs(4),
        ['<C-Space>'] = cmp.mapping.complete(),
        ['<C-e>'] = cmp.mapping.abort(),
        ['<CR>'] = cmp.mapping.confirm({ select = false }), -- Accept currently selected item. Set `select` to `false` to only confirm explicitly selected items.

    }),
    sources = cmp.config.sources({
        { name = 'nvim_lsp' },
        { name = 'nvim_lsp_signature_help' },
        { name = 'vsnip' },
    },
    {
        { name = 'buffer' },
    })
})

-- Use buffer source for '/' and '?'
cmp.setup.cmdline({ '/', '?' }, {
    mapping = cmp.mapping.preset.cmdline(),
    sources = {
        { name = 'buffer' }
    }
})

-- ###
-- lspconfig keybindings
-- ###

-- Use `:help vim.diagnostic.*` for documentation on any of the keybound functions
-- https://github.com/neovim/nvim-lspconfig
local opts = {
    noremap = true,
    silent = true
}
vim.keymap.set('n', '<space>e', vim.diagnostic.open_float, opts)
vim.keymap.set('n', '[d', vim.diagnostic.goto_prev, opts)
vim.keymap.set('n', ']d', vim.diagnostic.goto_next, opts)
vim.keymap.set('n', '<space>q', vim.diagnostic.setloclist, opts)

--- """
--- Misc keymappings
--- """

-- Bind Shift-Tab to the inverse of Tab (Ctrl-D by default)
-- https://stackoverflow.com/a/4766304
map("i", "<S-Tab>", "<C-d>")

-- Bind Option+f to the functions.buf_picker's open_relative function
vim.keymap.set('n', '<M-f>', function() require("functions.buf_picker").open_relative() end, { desc = "Insert relative file path" })

-- Define a function to toggle the terminal buffer
local function toggle_terminal()
  local term_buf = nil

  -- Iterate over all buffers to find one with buftype 'terminal'
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == 'terminal' then
        term_buf = buf
        break
    end
  end

  if term_buf then
    -- If a terminal buffer exists, open it in a vertical split.
    vim.cmd('vsplit')
    vim.cmd('buffer ' .. term_buf)
  else
    -- Otherwise, create a new terminal buffer
    vim.cmd('vsplit term://fish')
  end
end

local function hide_tool_windows()
    -- Lua's string.find is not true regex, and the hyphen has a special meaning.
    -- It must be escaped with '%'
    local neotreeSearchStr = 'neo%-tree'

    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(buf) then
            local bufname = vim.fn.bufname(buf)
            if vim.bo[buf].buftype == 'terminal' then
                -- Find every window displaying this terminal buffer and close it,
                -- but only when it isn't the last window open (closing the last
                -- window would exit neovim, which :hide also refused to do).
                for _, win in ipairs(vim.api.nvim_list_wins()) do
                    if vim.api.nvim_win_get_buf(win) == buf
                        and #vim.api.nvim_list_wins() > 1
                    then
                        vim.api.nvim_win_close(win, false)
                    end
                end
            elseif string.find(bufname, neotreeSearchStr) then
                vim.cmd(':Neotree close');
            end
        end
    end
end

-- Bind <leader>t to opening a vertical terminal
map("n", "<leader>t", toggle_terminal)
-- Bind <leader>t to exit terminal-mode
map("t", "<leader>t", "<C-\\><C-n>")
-- Bind <leader>x to hide the opened terminal
map({"t", "n"}, "<leader>x", hide_tool_windows)

-- Rebind x and Del keys to delete without overwriting the paste register
map("n", "<Del>", '"_x', opts)
map("n", "x", '"_x', opts)

-- Commenting (https://github.com/prdanelli/dotfiles/blob/41b5f75aabfcf77f25348d8d42c46281eb37df61/neovim/lua/config/keymaps.lua#L29)
map("n", "gco", "o<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Below" })
map("n", "gcO", "O<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Above" })

-- Insert relative/full path to current file
map("n", "<leader>yr", function() require("functions.buf_picker").open_relative() end, { desc = "Insert relative file path" })
map("n", "<leader>yf", "<cmd>let @+ = expand('%:p')<cr>", { desc = "Full Path", silent = true })

-- Diagnostic keymaps
map("n", "<leader>q", vim.diagnostic.setloclist, { desc = "[Q]uickfix list" })

vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = "*",
  callback = function()
    if vim.bo.filetype ~= "diff" and vim.bo.filetype ~= "gitcommit" then
      vim.cmd '%s/\\s\\+$//e'
    end
  end,
})

-- Make nvim interpret .hbs files as HTML
--vim.filetype.add({
--    extension = { hbs = "html" }
--})
