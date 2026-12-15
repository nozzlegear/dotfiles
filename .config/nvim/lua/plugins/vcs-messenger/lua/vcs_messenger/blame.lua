local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local os = _tl_compat and _tl_compat.os or os; local pcall = _tl_compat and _tl_compat.pcall or pcall; local string = _tl_compat and _tl_compat.string or string; local table = _tl_compat and _tl_compat.table or table; local api = vim.api
local config = require("vcs_messenger.config")
local git = require("vcs_messenger.git")
local history = require("vcs_messenger.history")
local popup = require("vcs_messenger.popup")
local jj = require("vcs_messenger.jj")
local vcs = require("vcs_messenger.vcs")

local vim_table = vim
local fs = vim_table["fs"]

local BlameOpts = {}






local Blame = {}

















local back
local forward
local yank_hash
local reveal_diff
local open_popup

local function split_args(str)
   if str == "" then
      return {}
   end
   local parts = vim.split(str, " ", true)
   local start = 1
   while start <= #parts and parts[start] == "" do
      start = start + 1
   end
   local stop = #parts
   while stop >= start and parts[stop] == "" do
      stop = stop - 1
   end
   local out = {}
   for i = start, stop do
      out[#out + 1] = parts[i]
   end
   return out
end

local function error_msg(b, msg)
   b.opts.on_error(msg)
end

local function spawn_git(b, args, callback)
   local g = git.new(config.git_command(), b.git_root)
   local ok, err = pcall(git.spawn, g, args, callback)
   if not ok then
      local msg = tostring(err)
      if not msg:match("^git%-messenger:") then
         msg = "git-messenger: " .. msg
      end
      error_msg(b, msg)
   end
end

local function append_lines(b, lines)
   local margins = config.popup_content_margins()
   if not margins then
      b.state.contents[#b.state.contents + 1] = ""
   end

   local input = lines
   if #input > 0 and input[#input] == "" then
      local trimmed = {}
      for i = 1, #input - 1 do
         trimmed[i] = input[i]
      end
      input = trimmed
   end

   local skip_first_nl = true
   for i = 1, #input do
      local line = input[i]
      local skip = false
      if skip_first_nl and line == "" then
         skip = true
      else
         skip_first_nl = false
      end
      if not skip then
         if margins then
            if line == "" then
               b.state.contents[#b.state.contents + 1] = ""
            else
               b.state.contents[#b.state.contents + 1] = " " .. line
            end
         else
            b.state.contents[#b.state.contents + 1] = line
         end
      end
   end

   if margins and #b.state.contents > 0 then
      local last = b.state.contents[#b.state.contents]
      if not last:match("^%s*$") then
         b.state.contents[#b.state.contents + 1] = ""
      end
   end
end

local function render(b)
   local p = b.popup
   p.contents = b.state.contents
   if b.state.prev_diff ~= b.state.diff then
      popup.set_buf_var(p, "__gitmessenger_diff", b.state.diff)
      local prev_is_word = b.state.prev_diff:match("%.word$") ~= nil
      local is_word = b.state.diff:match("%.word$") ~= nil
      if b.state.diff ~= "none" and (b.state.prev_diff == "none" or prev_is_word ~= is_word) then
         popup.set_syntax(p, is_word)
      end
   end
   popup.update(p)
end

open_popup = function(b)
   if b.has_popup and b.popup.bufnr ~= 0 then
      history.push(b.state)
      history.save(b.state)
      render(b)
      return
   end

   local mappings = {
      q = {
         run = function()
            if b.has_popup then
               popup.close(b.popup)
            end
         end,
         desc = "Close popup window",
      },
      o = {
         run = function() back(b) end,
         desc = "Back to older commit",
      },
      O = {
         run = function() forward(b) end,
         desc = "Forward to newer commit",
      },
      c = {
         run = function() yank_hash(b) end,
         desc = "Yank/copy current commit hash",
      },
      d = {
         run = function() reveal_diff(b, false, false) end,
         desc = "Toggle current file's diffs",
      },
      D = {
         run = function() reveal_diff(b, true, false) end,
         desc = "Toggle all diffs",
      },
      r = {
         run = function() reveal_diff(b, false, true) end,
         desc = "Toggle current file's word diffs",
      },
      R = {
         run = function() reveal_diff(b, true, true) end,
         desc = "Toggle all word diffs",
      },
   }

   local opts = popup.default_opts()
   opts.filetype = "gitmessengerpopup"
   opts.mappings = mappings
   opts.did_close = b.opts.did_close
   opts.has_did_close = true
   opts.enter = b.opts.enter_popup
   opts.has_enter = true

   history.push(b.state)
   local p = popup.new(b.state.contents, opts)
   b.popup = p
   b.has_popup = true
   popup.open(p)
   b.opts.did_open(b)
end

local function after_diff(b, next_diff, g)
   b.failed = g.exit_status ~= 0
   if b.failed then
      error_msg(b, git.cmd_failure(g))
      return
   end

   local popup_open = b.has_popup and b.popup.bufnr ~= 0
   if #g.stdout == 0 or (#g.stdout == 1 and g.stdout[1] == "") then
      return
   end

   local start = 1
   while start <= #g.stdout and not g.stdout[start]:match("^diff %-%-git ") do
      start = start + 1
   end
   if start > #g.stdout then
      return
   end
   local trimmed = {}
   for i = start, #g.stdout do
      trimmed[#trimmed + 1] = g.stdout[i]
   end

   append_lines(b, trimmed)
   history.set_diff(b.state, next_diff)

   if popup_open then
      render(b)
   else
      open_popup(b)
   end
end

local function after_log(b, g)
   b.failed = g.exit_status ~= 0
   if b.failed then
      error_msg(b, git.cmd_failure(g))
      return
   end
   if #g.stdout > 0 and not (#g.stdout == 1 and g.stdout[1] == "") then
      append_lines(b, g.stdout)
   end
   open_popup(b)
end


local function render_header_block(b, headers, summary)
   local header_width = 0
   for i = 1, #headers do
      local key = headers[i][1]
      if #key > header_width then
         header_width = #key
      end
   end

   local margins = config.popup_content_margins()
   b.state.contents = {}
   if margins then
      b.state.contents[#b.state.contents + 1] = ""
   end
   local margin = margins and " " or ""
   for i = 1, #headers do
      local key = headers[i][1]
      local value = headers[i][2]
      local pad = string.rep(" ", header_width - #key)
      b.state.contents[#b.state.contents + 1] = margin .. key .. ": " .. pad .. value
   end

   b.state.contents[#b.state.contents + 1] = ""
   b.state.contents[#b.state.contents + 1] = margin .. summary
   if margins then
      b.state.contents[#b.state.contents + 1] = ""
   end
end

local function spawn_jj(b, args, callback)
   local j = jj.new(config.jj_command(), b.jj_root)
   local ok, err = pcall(jj.spawn, j, args, callback)
   if not ok then
      local msg = tostring(err)
      if not msg:match("^git%-messenger:") then
         msg = "git-messenger: " .. msg
      end
      error_msg(b, msg)
   end
end


local function append_jj_diff(b, j, next_diff)
   if j.exit_status ~= 0 then
      b.failed = true
      error_msg(b, jj.cmd_failure(j))
      return false
   end
   if #j.stdout == 0 or (#j.stdout == 1 and j.stdout[1] == "") then
      return false
   end

   local start = 1
   while start <= #j.stdout and not j.stdout[start]:match("^diff %-%-git ") do
      start = start + 1
   end
   if start > #j.stdout then
      return false
   end
   local trimmed = {}
   for i = start, #j.stdout do
      trimmed[#trimmed + 1] = j.stdout[i]
   end

   append_lines(b, trimmed)
   history.set_diff(b.state, next_diff)
   return true
end


local function after_diff_jj(b, next_diff, j)
   local popup_open = b.has_popup and b.popup.bufnr ~= 0
   if append_jj_diff(b, j, next_diff) then
      if popup_open then
         render(b)
      else
         open_popup(b)
      end
   end
end

local function jj_render(b, meta)
   local headers = {
      { "History", "#" .. tostring(history.history_no(b.state)) },
      { "Changeset", meta.change_id },
      { "Author", meta.author_name .. " " .. meta.author_email },
   }
   if meta.author_name ~= meta.committer_name or meta.author_email ~= meta.committer_email then
      headers[#headers + 1] = { "Committer", meta.committer_name .. " " .. meta.committer_email }
   end
   if meta.author_epoch == meta.committer_epoch then
      headers[#headers + 1] = { "Date", tostring(os.date(config.date_format(), meta.author_epoch)) }
   else
      headers[#headers + 1] = { "Author Date", tostring(os.date(config.date_format(), meta.author_epoch)) }
      headers[#headers + 1] = { "Committer Date", tostring(os.date(config.date_format(), meta.committer_epoch)) }
   end




   local lines = {}
   for line in (meta.description .. "\n"):gmatch("([^\n]*)\n") do
      lines[#lines + 1] = line
   end
   if #lines > 0 and lines[#lines] == "" then
      table.remove(lines)
   end
   local summary = ""
   if #lines > 0 then
      summary = lines[1]
   end
   local body = {}
   for i = 2, #lines do
      body[#body + 1] = lines[i]
   end
   if summary == "" then
      summary = "(no description set)"
   end

   render_header_block(b, headers, summary)
   if #body > 0 then
      append_lines(b, body)
   end

   b.state.commit = meta.change_id
   b.current_change = meta.change_id
   b.state.diff_file_to = b.blame_file
   b.state.diff_file_from = b.blame_file
end



local function jj_attribute(b, change_id, include_diff)
   if b.oldest_change ~= "" and b.oldest_change == change_id then
      vim.api.nvim_echo({ { "git-messenger: " .. change_id .. " is the oldest changeset" } }, false, {})
      return
   end
   b.oldest_change = change_id

   spawn_jj(b, jj.metadata_args(change_id), function(j)
      if j.exit_status ~= 0 then
         b.failed = true
         error_msg(b, jj.cmd_failure(j))
         return
      end
      local meta = jj.parse_metadata(j.stdout)
      if meta == nil then
         b.failed = true
         error_msg(b, "git-messenger: Unexpected jj log output")
         return
      end
      local m = meta
      jj_render(b, m)

      if include_diff == "none" then
         open_popup(b)
         return
      end

      local paths = {}
      if include_diff == "current" then
         paths[#paths + 1] = b.state.diff_file_to
         local prev = b.state.diff_file_from
         if prev ~= "" and prev ~= b.state.diff_file_to then
            paths[#paths + 1] = prev
         end
      end
      spawn_jj(b, jj.diff_args(m.change_id, paths), function(j2)
         append_jj_diff(b, j2, include_diff)
         if not b.failed then
            open_popup(b)
         end
      end)
   end)
end


local function jj_start(b)
   spawn_jj(b, jj.annotate_args("", b.blame_file), function(j)
      if j.exit_status ~= 0 then
         b.failed = true
         error_msg(b, jj.cmd_failure(j))
         return
      end
      local attributed = jj.parse_attribution_line(j.stdout, b.line)
      if attributed == nil then
         b.failed = true
         error_msg(b, "git-messenger: Unexpected jj annotate output")
         return
      end
      local a = attributed
      jj_attribute(b, a.change_id, config.include_diff():lower())
   end)
end




local function jj_back(b)
   if b.current_change == "" then
      vim.api.nvim_echo({ { "git-messenger: No older changeset found" } }, false, {})
      return
   end
   history.set_diff(b.state, "none")
   b.prev_change = b.current_change .. "-"
   spawn_jj(b, jj.annotate_args(b.prev_change, b.blame_file), function(j)
      if j.exit_status == 0 then
         local attributed = jj.parse_attribution_line(j.stdout, b.line)
         if attributed ~= nil then
            local a = attributed
            jj_attribute(b, a.change_id, config.include_diff():lower())
            return
         end
      end
      vim.api.nvim_echo({ { "git-messenger: No older changeset found" } }, false, {})
   end)
end

reveal_diff = function(b, include_all, word_diff)
   if b.mode == "jj" and word_diff then
      vim.api.nvim_echo({ { "git-messenger: word diff is unavailable in jj mode" } }, false, {})
      return
   end
   local next_diff = include_all and "all" or "current"
   if word_diff then
      next_diff = next_diff .. ".word"
   end
   if b.state.diff == next_diff then
      next_diff = "none"
   end

   local margins = config.popup_content_margins()
   local diff_pattern = margins and " diff --git " or "diff --git "
   local diff_offset = margins and 2 or 3

   local diff_start = 0
   for i = 1, #b.state.contents do
      local line = b.state.contents[i]
      if line:sub(1, #diff_pattern) == diff_pattern then
         diff_start = i
         break
      end
   end
   if diff_start > 1 then
      local keep = diff_start - diff_offset
      local new_contents = {}
      for i = 1, #b.state.contents do
         if i <= keep then
            new_contents[#new_contents + 1] = b.state.contents[i]
         end
      end
      b.state.contents = new_contents
   end

   if next_diff == "none" then
      b.state.diff = next_diff
      render(b)
      return
   end

   local hash = b.state.commit
   if hash == "" then
      if b.mode == "jj" then
         error_msg(b, "Not a valid changeset id: " .. hash)
      else
         error_msg(b, "Not a valid commit hash: " .. hash)
      end
      return
   end
   if b.mode == "jj" then
      local paths = {}
      if not include_all then
         paths[#paths + 1] = b.state.diff_file_to
         local prev = b.state.diff_file_from
         if prev ~= "" and prev ~= b.state.diff_file_to then
            paths[#paths + 1] = prev
         end
      end
      spawn_jj(b, jj.diff_args(hash, paths), function(j2) after_diff_jj(b, next_diff, j2) end)
      return
   end
   local args
   if not hash:match("^0+$") then
      args = { "--no-pager", "show", "--no-color", "--pretty=format:%b", hash }
   else
      args = { "--no-pager", "diff", "--no-color", "HEAD" }
   end
   if word_diff then
      args[#args + 1] = "--word-diff=plain"
   end
   if not include_all then
      args[#args + 1] = "--"
      args[#args + 1] = b.state.diff_file_to
      local prev = b.state.diff_file_from
      if prev ~= "" and prev ~= b.state.diff_file_to then
         args[#args + 1] = prev
      end
   end
   spawn_git(b, args, function(g) after_diff(b, next_diff, g) end)
end

local function after_blame(b, g)
   b.failed = g.exit_status ~= 0
   if b.failed then
      local first_err = (#g.stderr > 0 and g.stderr[1]) or ""
      if first_err:match("has only %d+ lines?") or first_err:match("has only %d+ lines") then
         local oldest = b.oldest_commit ~= "" and b.oldest_commit or "It"
         vim.api.nvim_echo({ { "git-messenger: " .. oldest .. " is the oldest commit" } }, false, {})
         return
      end
      error_msg(b, git.cmd_failure(g))
      return
   end

   local stdout = g.stdout
   if #stdout < 11 then
      error_msg(b, "Unexpected `git blame` output: " .. table.concat(stdout, "\\n"))
      return
   end

   local hash = stdout[1]:match("^%x+") or ""
   if b.oldest_commit ~= "" and b.oldest_commit == hash then
      vim.api.nvim_echo({ { "git-messenger: " .. hash .. " is the oldest commit" } }, false, {})
      return
   end
   local not_committed_yet = hash:match("^0+$") ~= nil

   local author = stdout[2]:match("^author (.+)$") or ""
   local author_email = stdout[3]:match("^author%-mail (%S+)") or ""
   local committer = stdout[6]:match("^committer (.+)$") or ""
   local headers = {
      { "History", "#" .. tostring(history.history_no(b.state)) },
      { "Commit", hash },
      { "Author", author .. " " .. author_email },
   }
   if author ~= committer then
      local committer_email = stdout[7]:match("^committer%-mail (%S+)") or ""
      headers[#headers + 1] = { "Committer", committer .. " " .. committer_email }
   end

   local author_time = stdout[4]:match("^author%-time (%d+)")
   local committer_time = stdout[8]:match("^committer%-time (%d+)")
   if author_time ~= nil and committer_time ~= nil then
      local at = tonumber(author_time) or 0
      local ct = tonumber(committer_time) or 0
      if at == ct then
         headers[#headers + 1] = { "Date", tostring(os.date(config.date_format(), at)) }
      else
         headers[#headers + 1] = { "Author Date", tostring(os.date(config.date_format(), at)) }
         headers[#headers + 1] = { "Committer Date", tostring(os.date(config.date_format(), ct)) }
      end
   end

   local summary
   if not_committed_yet then
      summary = "This line is not committed yet"
   else
      summary = stdout[10]:match("^summary (.*)$") or ""
   end
   render_header_block(b, headers, summary)

   b.prev_commit = ""
   b.blame_file = ""
   b.state.diff_file_to = b.blame_file

   for i = 11, #stdout do
      local line = stdout[i]
      if line:sub(1, 1) == "\t" then
         break
      end
      local prev_hash, prev_file = line:match("^previous (%x+) (.+)$")
      if prev_hash ~= nil and prev_file ~= nil then
         b.prev_commit = prev_hash
         b.blame_file = prev_file
      else
         local filename = line:match("^filename (.+)$")
         if filename ~= nil and filename ~= "" then
            b.state.diff_file_to = filename
         end
      end
   end

   b.state.diff_file_from = b.blame_file
   b.oldest_commit = hash
   b.state.commit = hash

   local include_diff = config.include_diff():lower()
   if not_committed_yet then
      if include_diff == "none" then
         open_popup(b)
         return
      end
      local next_diff = "all"
      local args = { "--no-pager", "diff", "HEAD" }
      if include_diff == "current" then
         next_diff = "current"
         args[#args + 1] = b.blame_file
      end
      spawn_git(b, args, function(gg) after_diff(b, next_diff, gg) end)
      return
   end

   local args = { "--no-pager", "log", "--no-color", "-n", "1", "--pretty=format:%b" }
   if include_diff ~= "none" then
      if include_diff == "current" then
         history.set_diff(b.state, "current")
      else
         history.set_diff(b.state, "all")
      end
      args[#args + 1] = "-p"
      args[#args + 1] = "-m"
   end
   args[#args + 1] = hash
   if include_diff == "current" then
      args[#args + 1] = "--"
      args[#args + 1] = b.state.diff_file_to
      local prev = b.state.diff_file_from
      if prev ~= "" and prev ~= b.state.diff_file_to then
         args[#args + 1] = prev
      end
   end
   spawn_git(b, args, function(gg) after_log(b, gg) end)
end

back = function(b)
   if history.back(b.state) then
      render(b)
      return
   end
   if b.mode == "jj" then
      jj_back(b)
      return
   end
   if b.prev_commit == "" or b.oldest_commit:match("^0+$") ~= nil then
      vim.api.nvim_echo({ { "git-messenger: No older commit found" } }, false, {})
      return
   end
   history.set_diff(b.state, "none")
   local args = { "--no-pager", "blame", b.prev_commit, "-L", tostring(b.line) .. ",+1", "--porcelain" }
   local extra = split_args(config.extra_blame_args())
   for i = 1, #extra do
      args[#args + 1] = extra[i]
   end
   args[#args + 1] = "--"
   args[#args + 1] = b.blame_file
   spawn_git(b, args, function(g) after_blame(b, g) end)
end

forward = function(b)
   if history.forward(b.state) then
      render(b)
   elseif b.state.commit ~= "" then
      if b.mode == "jj" then
         vim.api.nvim_echo({ { "git-messenger: " .. b.state.commit .. " is the latest changeset" } }, false, {})
      else
         vim.api.nvim_echo({ { "git-messenger: " .. b.state.commit .. " is the latest commit" } }, false, {})
      end
   else
      vim.api.nvim_echo({ { "git-messenger: The latest commit" } }, false, {})
   end
end

yank_hash = function(b)
   local register = '"'
   local clipboard = tostring(api.nvim_get_option_value("clipboard", {}))
   if clipboard:find("unnamedplus", 1, true) ~= nil then
      register = "+"
   elseif clipboard:find("unnamed", 1, true) ~= nil then
      register = "*"
   end
   vim.fn.setreg(register, b.state.commit)
   if b.mode == "jj" then
      vim.api.nvim_echo({ { "git-messenger: yanked changeset id " .. b.state.commit } }, false, {})
   else
      vim.api.nvim_echo({ { "git-messenger: yanked commit hash " .. b.state.commit } }, false, {})
   end
end

local function start(b)
   if b.mode == "jj" then
      jj_start(b)
      return
   end
   local args = { "--no-pager", "blame", b.blame_file, "-L", tostring(b.line) .. ",+1", "--porcelain" }
   local extra = split_args(config.extra_blame_args())
   for i = 1, #extra do
      args[#args + 1] = extra[i]
   end
   spawn_git(b, args, function(g) after_blame(b, g) end)
end

local function new(file, line, opts)
   local resolved = vim.uv.fs_realpath(file)
   local f = resolved ~= nil and resolved or file
   local dir = fs["dirname"](fs["normalize"](fs["abspath"](f)))
   local v = vcs.detect(dir)
   local b = {
      state = history.new(f),
      line = line,
      git_root = "",
      mode = v.mode,
      jj_root = "",
      blame_file = f,
      prev_commit = "",
      oldest_commit = "",
      current_change = "",
      prev_change = "",
      oldest_change = "",
      opts = opts,
      popup = popup.new({}, popup.default_opts()),
      has_popup = false,
      failed = false,
   }
   if v.mode == "jj" then
      if v.error ~= "" then
         error_msg(b, v.error)
         return nil
      end
      b.jj_root = v.root
      return b
   end
   b.git_root = git.root_dir(dir)
   if b.git_root == "" then
      error_msg(b, "git-messenger: Directory '" .. dir .. "' is not inside a Git repository")
      return nil
   end
   return b
end

return {
   Blame = Blame,
   BlameOpts = BlameOpts,
   new = new,
   start = start,
   back = back,
   forward = forward,
   yank_hash = yank_hash,
   reveal_diff = reveal_diff,
   open_popup = open_popup,
}
