local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local math = _tl_compat and _tl_compat.math or math; local g = vim.g

local function is_nil(v)
   return v == nil or type(v) == "userdata"
end

local function default_bool(name, default)
   if g[name] == nil then
      g[name] = default
   end
end

local function default_string(name, default)
   if g[name] == nil then
      g[name] = default
   end
end

local function default_table(name, default)
   if g[name] == nil then
      g[name] = default
   end
end

local M = {}

function M.apply_defaults()
   default_bool("git_messenger_close_on_cursor_moved", true)
   default_string("git_messenger_git_command", "git")
   default_string("git_messenger_jj_command", "jj")
   default_bool("git_messenger_into_popup_after_show", true)
   default_bool("git_messenger_always_into_popup", false)
   default_string("git_messenger_preview_mods", "")
   default_string("git_messenger_extra_blame_args", "")
   default_string("git_messenger_include_diff", "none")

   default_string("git_messenger_date_format", "%c")
   default_bool("git_messenger_conceal_word_diff_marker", true)
   default_table("git_messenger_floating_win_opts", {})
   default_bool("git_messenger_vimpopup_enabled", false)
   default_table("git_messenger_vimpopup_win_opts", {})
   default_bool("git_messenger_popup_content_margins", true)
   default_bool("git_messenger_no_default_mappings", false)
end

function M.get_bool(name, default)
   local v = g[name]
   if is_nil(v) then
      return default
   end
   return (v and true or false)
end

function M.get_string(name, default)
   local v = g[name]
   if is_nil(v) then
      return default
   end
   if type(v) == "number" then
      return tostring(v)
   end
   return v
end

function M.get_number_or_nil(name)
   local v = g[name]
   if is_nil(v) then
      return nil
   end
   if type(v) == "number" then
      return math.floor(v)
   end
   return nil
end

function M.get_table(name)
   local v = g[name]
   if is_nil(v) or type(v) ~= "table" then
      return {}
   end
   return v
end

function M.close_on_cursor_moved()
   return M.get_bool("git_messenger_close_on_cursor_moved", true)
end

function M.git_command()
   return M.get_string("git_messenger_git_command", "git")
end

function M.jj_command()
   return M.get_string("git_messenger_jj_command", "jj")
end

function M.into_popup_after_show()
   return M.get_bool("git_messenger_into_popup_after_show", true)
end

function M.always_into_popup()
   return M.get_bool("git_messenger_always_into_popup", false)
end

function M.preview_mods()
   return M.get_string("git_messenger_preview_mods", "")
end

function M.extra_blame_args()
   return M.get_string("git_messenger_extra_blame_args", "")
end

function M.include_diff()
   return M.get_string("git_messenger_include_diff", "none")
end

function M.max_popup_height()
   return M.get_number_or_nil("git_messenger_max_popup_height")
end

function M.max_popup_width()
   return M.get_number_or_nil("git_messenger_max_popup_width")
end

function M.date_format()
   return M.get_string("git_messenger_date_format", "%c")
end

function M.conceal_word_diff_marker()
   return M.get_bool("git_messenger_conceal_word_diff_marker", true)
end

function M.floating_win_opts()
   return M.get_table("git_messenger_floating_win_opts")
end

function M.vimpopup_enabled()
   return M.get_bool("git_messenger_vimpopup_enabled", false)
end

function M.vimpopup_win_opts()
   return M.get_table("git_messenger_vimpopup_win_opts")
end

function M.popup_content_margins()
   return M.get_bool("git_messenger_popup_content_margins", true)
end

function M.no_default_mappings()
   return M.get_bool("git_messenger_no_default_mappings", false)
end

return M
