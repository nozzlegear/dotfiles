local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local string = _tl_compat and _tl_compat.string or string; local HistoryRecord = {}







local History = {}










local function copy_list(list)
   local out = {}
   for i = 1, #list do
      out[i] = list[i]
   end
   return out
end

local function set_diff(h, diff)
   h.prev_diff = h.diff
   h.diff = diff
end

local function new(filepath)
   return {
      commit = "",
      contents = {},
      diff_file_to = filepath,
      diff_file_from = filepath,
      diff = "none",
      prev_diff = "",
      _index = 0,
      _history = {},
   }
end

local function push(h)
   h._history[#h._history + 1] = {
      commit = h.commit,
      contents = {},
      diff_file_to = h.diff_file_to,
      diff_file_from = h.diff_file_from,
      diff = h.diff,
   }
   h._index = #h._history - 1
end

local function save(h)
   local len = #h._history
   if h._index > len or h._index < 0 then
      error(string.format(
      "FATAL: Invariant error on saving history. Index %d is out of range. Length of history is %d",
      h._index, len))

   end
   local e = h._history[h._index + 1]
   if h.commit ~= e.commit then
      error(string.format(
      "FATAL: Invariant error on saving history. Current commit hash %s is different from commit hash in history %s",
      h.commit, e.commit))

   end
   e.diff = h.diff
   e.contents = copy_list(h.contents)
   e.diff_file_to = h.diff_file_to
   e.commit = h.commit
   e.diff_file_from = h.diff_file_from
end

local function load_entry(h, index)
   local e = h._history[index + 1]
   h.contents = copy_list(e.contents)
   set_diff(h, e.diff)
   h.commit = e.commit
   h.diff_file_to = e.diff_file_to
   h.diff_file_from = e.diff_file_from
   h._index = index
end

local function history_no(h)
   return #h._history
end

local function back(h)
   local next_index = h._index + 1
   save(h)
   if #h._history <= next_index then
      return false
   end
   load_entry(h, next_index)
   return true
end

local function forward(h)
   local next_index = h._index - 1
   if next_index < 0 then
      return false
   end
   save(h)
   load_entry(h, next_index)
   return true
end

return {
   History = History,
   HistoryRecord = HistoryRecord,
   new = new,
   push = push,
   save = save,
   load = load_entry,
   history_no = history_no,
   set_diff = set_diff,
   back = back,
   forward = forward,
}
