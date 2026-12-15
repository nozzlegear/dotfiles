local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local api = vim.api
local config = require("vcs_messenger.config")
local vcs = require("vcs_messenger.vcs")









local vim_table = vim
local health = vim_table["health"]

local function check_job()
   health.ok("+job is available to execute Git command")
end

local function check_floating_window()
   local bufnr = api.nvim_create_buf(false, true)
   local ok, result = pcall(api.nvim_open_win, bufnr, false, {
      relative = "editor",
      row = 0,
      col = 0,
      width = 2,
      height = 2,
   })
   if ok and type(result) == "number" then
      api.nvim_win_close(result, true)
      api.nvim_buf_delete(bufnr, { force = true })
      health.ok("Floating window is available for popup window")
      return
   end
   if api.nvim_buf_is_valid(bufnr) then
      api.nvim_buf_delete(bufnr, { force = true })
   end
   health.error("Your Neovim is too old", {
      "Please update Neovim to 0.12.7 or later",
      "If the version does not fix the error, please make an issue at https://github.com/rhysd/git-messenger.vim",
   })
end

local function check_git_binary()
   local cmd = config.git_command()
   local ok, result = pcall(function()
      return vim.system({ cmd, "-C", ".", "--version" }, { text = true }):wait()
   end)
   if not ok then
      health.error("`" .. cmd .. "` command is not found. Please set proper command to g:git_messenger_git_command", {})
      return
   end
   local completed = result
   local output = tostring(completed.stdout):gsub("\r?\n", "")
   if completed.code ~= 0 then
      health.error("Git command `" .. cmd .. "` is broken (v1.8.5 or later is required): " .. output, {})
      return
   end

   health.ok("Git command `" .. cmd .. "` is available: " .. output)
end

local MIN_JJ_VERSION = { 0, 48, 0 }

local function parse_jj_version(output)
   local parts = { output:match("jj (%d+)%.(%d+)%.(%d+)") }
   if #parts < 3 then
      return nil
   end
   return {
      (tonumber(parts[1]) or 0),
      (tonumber(parts[2]) or 0),
      (tonumber(parts[3]) or 0),
   }
end

local function version_ge(v, min)
   for i = 1, 3 do
      if v[i] > min[i] then
         return true
      end
      if v[i] < min[i] then
         return false
      end
   end
   return true
end


local function jj_version_ok(output)
   local v = parse_jj_version(output)
   if v == nil then
      return false
   end
   local ver = v
   return version_ge(ver, MIN_JJ_VERSION)
end

local function check_jj_binary()
   local cmd = config.jj_command()
   local ok, result = pcall(function()
      return vim.system({ cmd, "--version" }, { text = true }):wait()
   end)
   if not ok then
      health.error("`" .. cmd .. "` command is not found. Please set proper command to g:git_messenger_jj_command", {})
      return
   end
   local completed = result
   local output = tostring(completed.stdout):gsub("\r?\n", "")
   if completed.code ~= 0 then
      health.error("Jujutsu command `" .. cmd .. "` is broken (v0.48.0 or later is required): " .. output, {})
      return
   end

   health.ok("Jujutsu command `" .. cmd .. "` is available: " .. output)
   if jj_version_ok(output) then
      health.ok("meets minimum supported version 0.48.0")
   else
      health.warn("Jujutsu version does not meet the minimum supported version 0.48.0: " .. output, {})
   end
end



local function check_vcs_mode()
   local dir = vim.uv.cwd() or ""
   local v = vcs.detect(dir)
   if v.mode == "jj" then
      if v.error ~= "" then
         health.error("jj repository detected but jj is unusable: " .. v.error, {})
         return
      end
      health.ok("jj mode is active for this repository")
      check_jj_binary()
   else
      health.info("git mode is active")
   end
end

local function check()
   health.start("vcs_messenger")
   check_job()
   check_git_binary()
   check_vcs_mode()
   check_floating_window()
end

return {
   check = check,
   jj_version_ok = jj_version_ok,
}
