local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local table = _tl_compat and _tl_compat.table or table



local Jj = {}










local ChangesetMeta = {}










local AttributionLine = {}






local ANNOTATE_TEMPLATE = 'line_number ++ " " ++ commit.change_id().short() ++ "\\n"'

local METADATA_TEMPLATE = 'change_id.short() ++ "\\x1f" ++ author.name() ++ "\\x1f"' ..
' ++ author.email() ++ "\\x1f" ++ committer.name() ++ "\\x1f"' ..
' ++ committer.email() ++ "\\x1f" ++ author.timestamp().format("%s") ++ "\\x1f"' ..
' ++ committer.timestamp().format("%s") ++ "\\x1f" ++ description ++ "\\x1e"'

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

local function spawn(j, args, on_exit)
   local cmdline = { j.cmd }
   for i = 1, #args do
      cmdline[#cmdline + 1] = args[i]
   end

   j.stdout = {}
   j.stderr = {}
   j.args = args
   j.on_exit = on_exit

   local stdout_feed = make_line_appender(j.stdout)
   local stderr_feed = make_line_appender(j.stderr)

   local ok, obj = pcall(vim.system, cmdline, {
      cwd = j.dir,
      stdout = function(_err, data)
         stdout_feed(data)
      end,
      stderr = function(_err, data)
         stderr_feed(data)
      end,
   }, function(out)
      vim.schedule(function()
         j.exit_status = out.code
         j.on_exit(j)
      end)
   end)

   if not ok then
      local err = tostring(obj)
      if err:match("ENOENT") then
         error("git-messenger: Command does not exist: " .. j.cmd)
      end
      error("git-messenger: Invalid arguments: " .. table.concat(args, " "))
   end

   local handle = obj
   j.handle = handle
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
      on_exit = function(_j) end,
   }
end

local function cmd_failure(j)
   return string.format(
   "git-messenger: %s: `%s %s` exited with non-zero status %d",
   table.concat(j.stderr, " "),
   j.cmd,
   table.concat(j.args, " "),
   j.exit_status)

end



local function annotate_args(rev, path)
   local args = { "file", "annotate", "--no-pager", "--ignore-working-copy" }
   if rev ~= "" then
      args[#args + 1] = "-r"
      args[#args + 1] = rev
   end
   args[#args + 1] = "-T"
   args[#args + 1] = ANNOTATE_TEMPLATE
   args[#args + 1] = path
   return args
end


local function metadata_args(change_id)
   return {
      "log",
      "-r",
      change_id,
      "--no-pager",
      "--no-graph",
      "--ignore-working-copy",
      "-T",
      METADATA_TEMPLATE,
   }
end


local function diff_args(change_id, paths)
   local args = { "diff", "--git", "--no-pager", "--ignore-working-copy", "-r", change_id }
   if #paths > 0 then
      args[#args + 1] = "--"
      for i = 1, #paths do
         args[#args + 1] = paths[i]
      end
   end
   return args
end


local function parse_attribution_line(stdout, line)
   for i = 1, #stdout do
      local num_str, change_id = stdout[i]:match("^(%d+) (%S+)$")
      if num_str ~= nil then
         local num = tonumber(num_str)
         if num ~= nil and num == line then
            return { line_number = line, change_id = change_id or "" }
         end
      end
   end
   return nil
end




local function parse_metadata(stdout)
   local blob = table.concat(stdout, "\n")
   local term = blob:find("\30", 1, true)
   if term == nil then
      return nil
   end
   local rest = blob:sub(term + 1)
   if rest ~= "" and rest ~= "\n" then
      return nil
   end
   local body = blob:sub(1, term - 1)
   local fields = {}
   local start = 1
   while true do
      local sep = body:find("\31", start, true)
      if sep == nil then
         fields[#fields + 1] = body:sub(start)
         break
      end
      fields[#fields + 1] = body:sub(start, sep - 1)
      start = sep + 1
   end
   if #fields < 8 then
      return nil
   end
   local description = fields[8]
   for i = 9, #fields do
      description = description .. "\n" .. fields[i]
   end
   return {
      change_id = fields[1],
      author_name = fields[2],
      author_email = fields[3],
      committer_name = fields[4],
      committer_email = fields[5],
      author_epoch = (tonumber(fields[6]) or 0),
      committer_epoch = (tonumber(fields[7]) or 0),
      description = description,
   }
end

return {
   Jj = Jj,
   ChangesetMeta = ChangesetMeta,
   AttributionLine = AttributionLine,
   new = new,
   spawn = spawn,
   cmd_failure = cmd_failure,
   annotate_args = annotate_args,
   metadata_args = metadata_args,
   diff_args = diff_args,
   parse_attribution_line = parse_attribution_line,
   parse_metadata = parse_metadata,
}
