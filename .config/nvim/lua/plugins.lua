-- Lazy package manager
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- latest stable release
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
    { "nvim-treesitter/nvim-treesitter",
      branch = "main",
      build = ":TSUpdate",
    },
    { 'stevearc/dressing.nvim', opts = {} },
    { 'akinsho/git-conflict.nvim', version = "*", config = true },
    -- Automatically turn off search highlighting after you're finished searching
    { 'romainl/vim-cool' },
    -- Neovim language server/config
    { 'neovim/nvim-lspconfig' },
    -- nvim-cmp provides autocompletion + utilities
    { 'hrsh7th/cmp-nvim-lsp' },
    { 'hrsh7th/cmp-buffer' },
    { 'hrsh7th/cmp-path' },
    { 'hrsh7th/cmp-cmdline' },
    { 'hrsh7th/nvim-cmp' },
    { 'hrsh7th/cmp-nvim-lsp-signature-help' },
    -- vsnip is required for nvim-cmp
    { 'hrsh7th/cmp-vsnip' },
    { 'hrsh7th/vim-vsnip' },
    -- Fuzzy Finder
    { 'junegunn/fzf' },
    -- { 'Shougo/deoplete.nvim', { 'do': ':UpdateRemotePlugins' } },
    -- Automatically turn off search highlighting after you're finished searching
    { 'romainl/vim-cool' },
    -- Line indent guides
    { 'lukas-reineke/indent-blankline.nvim' },
    -- Coc.nvim
    --{ 'neoclide/coc.nvim', {'branch': 'release'} },
    -- Mint
    { 'IrenejMarc/vim-mint' },
    -- Typescript
    --{ 'Quramy/tsuquyomi' },
    -- JSX syntax
    { 'peitalin/vim-jsx-typescript' },
    -- Stylus syntax
    { 'iloginow/vim-stylus' },
    -- Fish syntax
    { 'khaveesh/vim-fish-syntax' },
    -- Commenting functions
    { 'preservim/nerdcommenter' },
    -- Applescript utilities
    { 'mityu/vim-applescript' },
    -- Nvim lua support for coc
    --{ 'rafcamlet/coc-nvim-lua' },
    -- Neovim statusline
    --{ 'adelarsq/neoline.vim' },
    -- Dotnet
    { 'adelarsq/neofsharp.vim' },
    --{ 'OmniSharp/omnisharp-vim' },
    -- A plugin to visualise and resolve merge conflicts in neovim
    {'akinsho/git-conflict.nvim', version = "*", config = true},
    -- Prettier quickfix/location list windows for NeoVim
    {'yorickpeterse/nvim-pqf'},
    { 'catppuccin/nvim', name = 'catppuccin', priority = 1000 },
    { 'nvim-neo-tree/neo-tree.nvim', branch = "v3.x",
      dependencies = {
        "nvim-lua/plenary.nvim",
        "nvim-tree/nvim-web-devicons",
        "MunifTanjim/nui.nvim",
      },
      config = require("plugin-configs.neo-tree")
    },
    { 'mustache/vim-mustache-handlebars' },
    { "deponian/nvim-base64",
      version = "*",
      keys = {
        -- Decode/encode selected sequence from/to base64
        -- (mnemonic: [b]ase64)
        { "<Leader>b", "<Plug>(FromBase64)", mode = "x" },
        { "<Leader>B", "<Plug>(ToBase64)", mode = "x" },
      },
      config = function()
        require("nvim-base64").setup()
      end,
    },
    { 'evanleck/vim-svelte',
      config = function()
          --let g:svelte_preprocessors = ['typescript']
          vim.api.nvim_create_autocmd('FileType', {
              pattern = "svelte",
              callback = function()
                  vim.bo.commentstring = '// %s'
              end
          })
      end
    },
    {
      "apple/pkl-neovim",
      lazy = true,
      ft = "pkl",
      dependencies = {
        {
          "nvim-treesitter/nvim-treesitter",
          branch = "main",
          build = function(_)
            vim.cmd("TSUpdate")
          end,
        },
        "L3MON4D3/LuaSnip",
      },
      build = function()
        require('pkl-neovim').init()

        -- Set up syntax highlighting.
        vim.cmd("TSInstall pkl")
      end,
      config = function()
        -- Set up snippets.
        require("luasnip.loaders.from_snipmate").lazy_load()

        -- Configure pkl-lsp
        vim.g.pkl_neovim = {
          -- if pkl-lsp is installed with brew:
          start_command = { "pkl-lsp" },
          pkl_cli_path = "/opt/homebrew/bin/pkl"
        }
      end,
    },
    {
        "oug-t/difi.nvim",
        event = "VeryLazy",
        keys = {
            -- Context-aware: Syncs with CLI target (e.g. main) or defaults to HEAD
            { "<leader>df", ":Difi<CR>", desc = "Toggle Difi" },
        },
    },
    {
        -- Mason manages external tooling (LSP servers, DAP adapters, linters, formatters)
        "mason-org/mason.nvim",
        opts = {}
    },
    {
        "WhoIsSethDaniel/mason-tool-installer.nvim",
        dependencies = { "mason-org/mason.nvim" },
        config = require("plugin-configs.mason-tool-installer")
    },
    {
        -- Fuzzy picker UI built on top of fzf. Used for buffer/file switching.
        "ibhagwan/fzf-lua",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        keys = {
            -- <C-p>: open buffers (MRU) + unignored project files, like classic fzf <C-p>
            { "<C-p>", function() require("functions.buf_picker").open() end,
              desc = "Buffers + project files" },
            -- <leader>f: files opened in previous sessions (catches /tmp files, commit messages, etc.)
            { "<leader>f", function() require("fzf-lua").oldfiles({ include_current_session = true }) end,
              desc = "Recent files (oldfiles)" },
        },
        opts = {
            winopts = {
                height  = 0.5,
                width   = 0.7,
                row     = 0.3,
                preview = { hidden = "hidden" },
            },
        },
    },
    {
        "HakonHarnes/img-clip.nvim",
        event = "BufEnter",
        opts = {
            default = {
                dir_path = "assets",
                file_name = "%Y-%m-%d-%H-%M-%S",
                prompt_for_file_name = false,
                use_absolute_path = false,
                relative_to_current_file = true,
                insert_mode_after_paste = true,
            },
        },
        keys = {
            {
                "<C-v>",
                function() require("img-clip").paste_image() end,
                mode = "i",
                desc = "Paste image from clipboard",
            },
        },
    },
    {
        -- git-messenger.vim (local build): shows the commit/changeset that last
        -- modified the line under the cursor in a floating popup. Deployed from
        -- ~/Repos/vcs-messenger.neovim via `just install`.
        dir = vim.fn.stdpath("config") .. "/lua/plugins/vcs-messenger",
        init = function()
            -- Suppress the default <Leader>gm mapping; <leader>h is bound below.
            vim.g.git_messenger_no_default_mappings = true
        end,
        config = function()
            vim.keymap.set("n", "<leader>h", "<Plug>(git-messenger)",
                { desc = "Git/jj messenger: blame under cursor" })
        end,
    },
})
