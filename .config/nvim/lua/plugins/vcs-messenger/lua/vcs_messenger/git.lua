local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local table = _tl_compat and _tl_compat.table or table; local vim_table = vim
local fs = vim_table["fs"]

local Git = {}










local function normalize_dir(from)
   local abs = fs["abspath"](from)
   return fs["normalize"](abs)
end

local function find_dotgit(from)
   local normalized = normalize_dir(from)
   if normalized:sub(-1) == "/" then
      normalized = normalized:sub(1, #normalized - 1)
   end

   local root = fs["root"](normalized, ".git")
   if root == nil then
      return ""
   end

   local dotgit = fs["joinpath"](root, ".git")
   if normalized == dotgit then
      return ""
   end
   local next_char = normalized:sub(#dotgit + 1, #dotgit + 1)
   if next_char == "/" or next_char == "\\" then
      return ""
   end

   return root
end

local function root_dir(from)
   local f = normalize_dir(from)
   if f:sub(-1) == "/" then
      f = f:sub(1, #f - 1)
   end
   return find_dotgit(f)
end

local function make_line_appender(target)
   local buffer = ""
   return function(data)
      if data == nil then
         if #buffer > 0 then
            if buffer:sub(-1) == "\r" then
               buffer = buffer:sub(1, #buffer - 1)
            end
            target[#target + 1] = buffer
            buffer = ""
         end
         return
      end

      local chunk = buffer .. data
      local start = 1
      while true do
         local newline = chunk:find("\n", start, true)
         if newline == nil then
            break
         end
         local line = chunk:sub(start, newline - 1)
         if line:sub(-1) == "\r" then
            line = line:sub(1, #line - 1)
         end
         target[#target + 1] = line
         start = newline + 1
      end
      buffer = chunk:sub(start)
   end
end

local function spawn(g, args, on_exit)
   local cmdline = { g.cmd, "-C", g.dir }
   for i = 1, #args do
      cmdline[#cmdline + 1] = args[i]
   end

   g.stdout = {}
   g.stderr = {}
   g.args = args
   g.on_exit = on_exit

   local stdout_feed = make_line_appender(g.stdout)
   local stderr_feed = make_line_appender(g.stderr)

   local ok, obj = pcall(vim.system, cmdline, {
      cwd = g.dir,
      stdout = function(_err, data)
         stdout_feed(data)
      end,
      stderr = function(_err, data)
         stderr_feed(data)
      end,
   }, function(out)
      vim.schedule(function()
         g.exit_status = out.code
         g.on_exit(g)
      end)
   end)

   if not ok then
      local err = tostring(obj)
      if err:match("ENOENT") then
         error("git-messenger: Command does not exist: " .. g.cmd)
      end
      error("git-messenger: Invalid arguments: " .. table.concat(args, " "))
   end

   local handle = obj
   g.handle = handle
   return handle
end

local function new(cmd, dir)
   return {
      cmd = cmd,
      dir = dir,
      args = {},
      stdout = {},
      stderr = {},
      exit_status = 0,
      on_exit = function(_g) end,
   }
end

local function cmd_failure(g)
   return string.format(
   "git-messenger: %s: `%s %s` exited with non-zero status %d",
   table.concat(g.stderr, " "),
   g.cmd,
   table.concat(g.args, " "),
   g.exit_status)

end

return {
   Git = Git,
   root_dir = root_dir,
   spawn = spawn,
   new = new,
   cmd_failure = cmd_failure,
}
