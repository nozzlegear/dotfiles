local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local config = require("vcs_messenger.config")

local vim_table = vim
local fs = vim_table["fs"]





local VcsMode = {}





local function normalize_dir(from)
   local abs = fs["abspath"](from)
   return fs["normalize"](abs)
end


local function detect(dir)
   local normalized = normalize_dir(dir)
   if normalized:sub(-1) == "/" then
      normalized = normalized:sub(1, #normalized - 1)
   end

   local jj_root = fs["root"](normalized, ".jj")
   if jj_root == nil then
      return { mode = "git", root = "", error = "" }
   end

   local cmd = config.jj_command()
   local ok, result = pcall(function()
      return vim.system({ cmd, "root" }, { text = true, cwd = normalized }):wait()
   end)
   if not ok then
      return {
         mode = "jj",
         root = "",
         error = "git-messenger: jj root failed in '" .. normalized ..
         "': jj command not found. jj mode requires a working jj executable (see :checkhealth vcs_messenger).",
      }
   end

   local completed = result
   if completed.code ~= 0 then
      local detail = tostring(completed.stderr):gsub("%s+$", "")
      if detail == "" then
         detail = "jj exited with status " .. tostring(completed.code)
      end
      return {
         mode = "jj",
         root = "",
         error = "git-messenger: jj root failed in '" .. normalized .. "': " .. detail ..
         ". jj mode requires a working jj executable (see :checkhealth vcs_messenger).",
      }
   end

   local root = tostring(completed.stdout):gsub("%s+$", "")
   return { mode = "jj", root = root, error = "" }
end

return {
   VcsMode = VcsMode,
   detect = detect,
}
