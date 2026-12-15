local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local math = _tl_compat and _tl_compat.math or math; local pairs = _tl_compat and _tl_compat.pairs or pairs; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local table = _tl_compat and _tl_compat.table or table; local api = vim.api
local fn = vim.fn
local config = require("vcs_messenger.config")
local syntax = require("vcs_messenger.syntax")

local Pos = {}




local PopupMapping = {}




local PopupOpts = {}








local Popup = {}










local function noop(_p) end

local function default_opts()
   return {
      filetype = "gitmessengerpopup",
      mappings = {},
      did_close = noop,
      has_did_close = false,
      enter = false,
      has_enter = false,
   }
end

local function copy_table(src)
   local out = {}
   for k, v in pairs(src) do
      out[k] = v
   end
   return out
end

local function merge(dst, src)
   local out = copy_table(dst)
   for k, v in pairs(src) do
      out[k] = v
   end
   return out
end

local function get_global_pos()
   local pos = api.nvim_win_get_position(api.nvim_get_current_win())
   local row = math.floor(pos[1]) + 1 + math.floor(fn.winline()) - 1
   local col = math.floor(pos[2]) + 1 + math.floor(fn.wincol()) - 1
   return { row = row, col = col }
end

local function window_size(p)
   local margins = config.popup_content_margins()
   local margin = margins and 1 or 0
   local max_width = config.max_popup_width()
   local has_max_width = max_width ~= nil
   local adjusted_max = 0
   if has_max_width then
      adjusted_max = max_width - margin
   end

   local width = 0
   local height = 0
   for i = 1, #p.contents do
      local lw = math.floor(fn.strdisplaywidth(p.contents[i]))
      local wrapped = false
      if lw > width then
         if has_max_width and lw > adjusted_max then
            height = height + math.floor(lw / adjusted_max) + 1
            width = adjusted_max
            wrapped = true
         else
            width = lw
         end
      end
      if not wrapped then
         height = height + 1
      end
   end
   width = width + margin

   local max_height = config.max_popup_height()
   if max_height ~= nil and height > max_height then
      height = max_height
   end
   return width, height
end

local function floating_win_opts(p, width, height)
   local user = config.floating_win_opts()
   local border = 0
   local b = user["border"]
   if type(b) == "string" and (b == "single" or b == "double" or b == "rounded" or b == "solid") then
      border = 2
   end

   local vert = "N"
   local row = p.opened_at.row
   if p.opened_at.row + height + border > vim.o.lines - 1 then
      vert = "S"
      row = p.opened_at.row - 1 - border
   end

   local hor = "W"
   local col = p.opened_at.col - 1
   if p.opened_at.col + width + border > vim.o.columns then
      hor = "E"
      col = p.opened_at.col - border
   end

   local defaults = {
      relative = "editor",
      anchor = vert .. hor,
      row = row,
      col = col,
      width = width,
      height = height,
      style = "minimal",
   }
   return merge(defaults, user)
end

local function set_buf_opt(bufnr, name, value)
   api.nvim_set_option_value(name, value, { buf = bufnr })
end

local function set_win_opt(win_id, name, value)
   api.nvim_set_option_value(name, value, { win = win_id })
end

local function p_echo_help(p)
   local maps = {}
   for key, _mapping in pairs(p.opts.mappings) do
      maps[#maps + 1] = key
   end
   if #maps == 0 then
      return
   end
   table.sort(maps)
   maps[#maps + 1] = "?"

   for i = 1, #maps do
      local key = maps[i]
      local desc = "Show this help"
      if key ~= "?" then
         desc = p.opts.mappings[key].desc
      end
      local chunks = {
         { " " .. key, "Identifier" },
         { " : ", "Comment" },
         { desc, "Normal" },
      }
      api.nvim_echo(chunks, false, {})
   end
end

local function p_get_winnr(p)
   if p.bufnr == 0 or not api.nvim_win_is_valid(p.win_id) then
      return 0
   end
   return api.nvim_win_get_number(p.win_id)
end

local function p_close(p)
   if p.bufnr == 0 then
      return
   end
   local bufnr = p.bufnr
   local win_id = p.win_id
   p.bufnr = 0
   p.win_id = 0

   if win_id ~= 0 and api.nvim_win_is_valid(win_id) then
      api.nvim_win_close(win_id, true)
   end
   if bufnr ~= 0 and api.nvim_buf_is_valid(bufnr) then
      api.nvim_buf_delete(bufnr, { force = true })
   end
   if p.opts.has_did_close then
      p.opts.did_close(p)
   end
end

local function convert_scroll(map)
   local m = map:match("^C%-(.)$")
   if m then
      local code = m:upper():byte()
      return string.char(code - 64)
   end
   return map
end

local function p_scroll(p, map)
   if p.win_id == 0 or not api.nvim_win_is_valid(p.win_id) then
      return
   end
   local key = convert_scroll(map)
   api.nvim_win_call(p.win_id, function()
      vim.cmd("normal! " .. key)
      return 0
   end)
end

local function p_into(p)
   if p.win_id ~= 0 and api.nvim_win_is_valid(p.win_id) then
      api.nvim_set_current_win(p.win_id)
   end
end

local function p_cursor_moved(p)
   local now = get_global_pos()
   return now.row ~= p.opened_at.row or now.col ~= p.opened_at.col
end

local function p_set_buf_var(p, name, value)
   if p.bufnr ~= 0 and api.nvim_buf_is_valid(p.bufnr) then
      api.nvim_buf_set_var(p.bufnr, name, value)
   end
end

local function p_set_syntax(p, word_diff)
   if p.bufnr ~= 0 and api.nvim_buf_is_valid(p.bufnr) then
      syntax.setup(p.bufnr, word_diff)
   end
end

local function setup_keymaps(p)
   local has_maps = false
   for key, mapping in pairs(p.opts.mappings) do
      has_maps = true
      vim.keymap.set("n", key, function()
         mapping.run()
      end, ({ buf = p.bufnr, silent = true, nowait = true }))
   end
   if has_maps then
      vim.keymap.set("n", "?", function()
         p_echo_help(p)
      end, ({ buf = p.bufnr, silent = true, nowait = true }))
   end
end

local function p_open(p)
   p.opened_at = get_global_pos()
   p.opener_bufnr = api.nvim_get_current_buf()
   p.opener_winid = api.nvim_get_current_win()
   p.type = "floating"

   local width, height = window_size(p)
   local opts = floating_win_opts(p, width, height)
   local bufnr = api.nvim_create_buf(false, true)
   local should_enter = (not p.opts.has_enter) or p.opts.enter
   local win_id = api.nvim_open_win(bufnr, should_enter, opts)

   set_win_opt(win_id, "winhighlight", "Normal:gitmessengerPopupNormal")
   set_buf_opt(bufnr, "buftype", "nofile")
   set_buf_opt(bufnr, "bufhidden", "wipe")
   set_buf_opt(bufnr, "modified", false)
   set_buf_opt(bufnr, "buflisted", false)
   set_buf_opt(bufnr, "swapfile", false)
   set_buf_opt(bufnr, "modeline", false)
   set_win_opt(win_id, "number", false)
   set_win_opt(win_id, "cursorline", false)
   set_win_opt(win_id, "wrap", true)
   set_win_opt(win_id, "relativenumber", false)
   set_win_opt(win_id, "signcolumn", "no")
   set_win_opt(win_id, "foldenable", false)
   set_win_opt(win_id, "spell", false)
   set_win_opt(win_id, "list", false)
   set_win_opt(win_id, "conceallevel", 2)

   set_buf_opt(bufnr, "modifiable", true)
   api.nvim_buf_set_lines(bufnr, 0, -1, false, p.contents)
   set_buf_opt(bufnr, "modified", false)
   set_buf_opt(bufnr, "modifiable", false)

   p.bufnr = bufnr
   p.win_id = win_id

   setup_keymaps(p)

   if p.opts.filetype ~= "" then
      set_buf_opt(bufnr, "filetype", p.opts.filetype)
   end
   syntax.setup(bufnr, false)

   api.nvim_buf_set_var(bufnr, "__gitmessenger_popup", "open")

   api.nvim_create_autocmd({ "BufLeave", "BufWipeout" }, ({
      buf = bufnr,
      once = true,
      callback = function(_args)
         p_close(p)
      end,
   }))
end

local function p_update(p)
   if p.bufnr == 0 or not api.nvim_buf_is_valid(p.bufnr) then
      return
   end
   local width, height = window_size(p)
   if p.win_id ~= 0 and api.nvim_win_is_valid(p.win_id) then
      api.nvim_win_set_config(p.win_id, floating_win_opts(p, width, height))
   end
   set_buf_opt(p.bufnr, "modifiable", true)
   api.nvim_buf_set_lines(p.bufnr, 0, -1, false, p.contents)
   set_buf_opt(p.bufnr, "modified", false)
   set_buf_opt(p.bufnr, "modifiable", false)
end

local function new(contents, opts)
   return {
      contents = contents,
      opts = opts,
      bufnr = 0,
      win_id = 0,
      opener_bufnr = 0,
      opener_winid = 0,
      opened_at = { row = 0, col = 0 },
      type = "floating",
   }
end

local function close_current_popup()
   local win_id = api.nvim_get_current_win()
   if not api.nvim_win_is_valid(win_id) then
      return false
   end
   local var_ok, value = pcall(api.nvim_buf_get_var, api.nvim_get_current_buf(), "__gitmessenger_popup")
   if not var_ok or value == nil then
      return false
   end

   return true
end

return {
   Popup = Popup,
   PopupOpts = PopupOpts,
   PopupMapping = PopupMapping,
   Pos = Pos,
   new = new,
   open = p_open,
   close = p_close,
   update = p_update,
   scroll = p_scroll,
   into = p_into,
   cursor_moved = p_cursor_moved,
   echo_help = p_echo_help,
   get_winnr = p_get_winnr,
   window_size = window_size,
   floating_win_opts = floating_win_opts,
   default_opts = default_opts,
   noop_did_close = noop,
   set_buf_var = p_set_buf_var,
   set_syntax = p_set_syntax,
   close_current_popup = close_current_popup,
}
