local api = vim.api
local config = require("vcs_messenger.config")

if vim.g.loaded_git_messenger ~= nil then
   return {}
end
vim.g.loaded_git_messenger = 1
config.apply_defaults()

local function set_keymap(mode, lhs, rhs, opts)
   vim.keymap.set(mode, lhs, rhs, (opts))
end

api.nvim_create_user_command(
"GitMessenger",
function(_args)
   require("vcs_messenger").new(
   api.nvim_buf_get_name(0),
   api.nvim_win_get_cursor(0)[1],
   api.nvim_get_current_buf())

end,
{ nargs = 0, bar = true })

api.nvim_create_user_command(
"GitMessengerClose",
function(_args)
   require("vcs_messenger").close_popup(api.nvim_get_current_buf())
end,
{ nargs = 0, bar = true })


set_keymap("n", "<Plug>(git-messenger)", function()
   require("vcs_messenger").new(
   api.nvim_buf_get_name(0),
   api.nvim_win_get_cursor(0)[1],
   api.nvim_get_current_buf())

end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-close)", function()
   require("vcs_messenger").close_popup(api.nvim_get_current_buf())
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-into-popup)", function()
   require("vcs_messenger").into_popup(api.nvim_get_current_buf())
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-down-1)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-e")
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-up-1)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-y")
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-down-page)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-f")
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-up-page)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-b")
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-down-half)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-d")
end, { silent = true })
set_keymap("n", "<Plug>(git-messenger-scroll-up-half)", function()
   require("vcs_messenger").scroll(api.nvim_get_current_buf(), "C-u")
end, { silent = true })

if not config.no_default_mappings() then
   set_keymap("n", "<Leader>gm", "<Plug>(git-messenger)", { remap = true })
end

return {}
