local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local pairs = _tl_compat and _tl_compat.pairs or pairs; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local api = vim.api
local config = require("vcs_messenger.config")
local blame = require("vcs_messenger.blame")
local popup = require("vcs_messenger.popup")

local all_popups = {}
local close_autocmds = {}
local buf_enter_autocmd = 0

local close_popup_local
local close_popup

local function delete_buf_enter_autocmd()
   if buf_enter_autocmd ~= 0 then
      pcall(api.nvim_del_autocmd, buf_enter_autocmd)
      buf_enter_autocmd = 0
   end
end

local function popup_for(bufnr)
   local p = all_popups[bufnr]
   if p == nil then
      return nil
   end
   if p.bufnr == 0 or not api.nvim_buf_is_valid(p.bufnr) then
      all_popups[bufnr] = nil
      return nil
   end
   return p
end

local function split_error_lines(errmsg)
   local normalized = errmsg:gsub("\r\n", "\n")
   local lines = vim.split(normalized, "\n", true)
   local start = 1
   while start <= #lines and lines[start] == "" do
      start = start + 1
   end
   local stop = #lines
   if stop >= start and lines[stop] == "" then
      stop = stop - 1
   end
   local out = {}
   for i = start, stop do
      out[#out + 1] = lines[i]
   end
   return out
end

local function on_error(errmsg)
   local lines = split_error_lines(errmsg)
   for i = 1, #lines do
      local chunks = { { lines[i], "ErrorMsg" } }
      api.nvim_echo(chunks, true, {})
   end
end

local function on_close(raw)
   local p = raw
   local opener = p.opener_bufnr
   if all_popups[opener] == p then
      all_popups[opener] = nil
   end
   local autocmd_id = close_autocmds[opener]
   if autocmd_id ~= nil then
      pcall(api.nvim_del_autocmd, autocmd_id)
      close_autocmds[opener] = nil
   end
   if next(all_popups) == nil then
      delete_buf_enter_autocmd()
   end
end

local function on_buf_enter()
   local bufnr = api.nvim_get_current_buf()
   local copy = {}
   for key, value in pairs(all_popups) do
      copy[key] = value
   end
   for _, value in pairs(copy) do
      if value.bufnr ~= bufnr then
         popup.close(value)
      end
   end
end

local function on_open(raw)
   local b = raw
   local p = b.popup
   if p.bufnr == 0 or not api.nvim_buf_is_valid(p.bufnr) then
      all_popups[p.opener_bufnr] = nil
      return
   end
   local opener = p.opener_bufnr
   all_popups[opener] = p

   if config.close_on_cursor_moved() then
      local old_id = close_autocmds[opener]
      if old_id ~= nil then
         pcall(api.nvim_del_autocmd, old_id)
      end
      local autocmd_id = api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "InsertEnter" }, ({
         buf = opener,
         callback = function(_args)
            local current = popup_for(opener)
            if current == nil then
               local stored = close_autocmds[opener]
               if stored ~= nil then
                  pcall(api.nvim_del_autocmd, stored)
                  close_autocmds[opener] = nil
               end
               return
            end
            if current ~= nil and popup.cursor_moved(current) then
               local stored = close_autocmds[opener]
               if stored ~= nil then
                  pcall(api.nvim_del_autocmd, stored)
                  close_autocmds[opener] = nil
               end
               close_popup_local(opener)
            end
         end,
      }))
      close_autocmds[opener] = autocmd_id
   end

   if buf_enter_autocmd == 0 then
      buf_enter_autocmd = api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
         callback = function(_args)
            on_buf_enter()
         end,
      })
   end
end

local function close_current_popup()
   local bufnr = api.nvim_get_current_buf()
   for _, p in pairs(all_popups) do
      if p.bufnr == bufnr then
         popup.close(p)
         return true
      end
   end
   return false
end

close_popup_local = function(bufnr)
   if close_current_popup() then
      return
   end
   local p = popup_for(bufnr)
   if p ~= nil then
      popup.close(p)
   end
end

close_popup = function(bufnr)
   close_popup_local(bufnr)
end

local function new(file, line, bufnr)
   if close_current_popup() then
      return
   end

   if config.into_popup_after_show() then
      local p = all_popups[bufnr]
      if p ~= nil and p.bufnr ~= 0 and api.nvim_buf_is_valid(p.bufnr) then
         popup.into(p)
         return
      end
   end

   local previous = all_popups[bufnr]
   if previous ~= nil then
      popup.close(previous)
   end

   local opts = {
      did_open = on_open,
      did_close = on_close,
      on_error = on_error,
      enter_popup = config.always_into_popup(),
   }
   local b = blame.new(file, line, opts)
   if b ~= nil then
      blame.start(b)
   end
end

local function scroll(bufnr, map)
   local p = popup_for(bufnr)
   if p ~= nil then
      popup.scroll(p, map)
   end
end

local function into_popup(bufnr)
   local p = popup_for(bufnr)
   if p ~= nil then
      popup.into(p)
   end
end

return {
   version = "0.1.0",
   new = new,
   close_popup = close_popup,
   scroll = scroll,
   into_popup = into_popup,
}
