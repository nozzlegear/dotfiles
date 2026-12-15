local api = vim.api
local config = require("vcs_messenger.config")



local function execute(cmd)
   vim.cmd(cmd)
end

local function set_default_link(name, target)
   api.nvim_set_hl(0, name, { link = target, default = true })
end

local function setup_in_buffer(bufnr, word_diff)
   local margins = config.popup_content_margins()
   local margin_pat = margins and "^ " or "^"

   execute("syntax clear")
   execute("syn sync minlines=" .. tostring(vim.o.lines))

   execute('syn match gitmessengerHeader "' .. margin_pat ..
   [=[\%(History\|Commit\|\%(Author \|Committer \)\=Date\|Author\|Committer\):]=] .. '" display')
   execute('syn match gitmessengerHash "\\%(' .. margin_pat ..
   [=[Commit: \+\)\@<=[[:xdigit:]]\+]=] .. '" display')
   execute('syn match gitmessengerHistory "\\%(' .. margin_pat ..
   [=[History: \+\)\@<=#\d\+]=] .. '" display')
   execute('syn match gitmessengerEmail "\\%(' .. margin_pat ..
   [=[\%(Author\|Committer\): \+.*\)\@<=<.\+>]=] .. '" display')

   if word_diff then
      if config.conceal_word_diff_marker() then
         execute([[syn region diffWordsRemoved matchgroup=Conceal start=/\[-/ end=/-]/ concealends oneline contained containedin=gitDiff]])
         execute([[syn region diffWordsAdded matchgroup=Conceal start=/{+/ end=/+}/ concealends oneline contained containedin=gitDiff]])
      else
         execute([[syn region diffWordsRemoved start=/\[-/ end=/-]/ oneline contained containedin=gitDiff]])
         execute([[syn region diffWordsAdded start=/{+/ end=/+}/ oneline contained containedin=gitDiff]])
      end
   else
      execute('syn match diffRemoved "' .. margin_pat .. '-.*" contained containedin=gitDiff display')
      execute('syn match diffAdded "' .. margin_pat .. '+.*" contained containedin=gitDiff display')
   end

   execute('syn match diffFile "' .. margin_pat .. 'diff --git .*" display')
   execute('syn match diffOldFile "' .. margin_pat .. [[--- \(a\>.*\|/dev/null\)]] .. '" display')
   execute('syn match diffNewFile "' .. margin_pat .. [[+++ \(b\>.*\|/dev/null\)]] .. '" display')
   execute('syn match diffIndexLine "' .. margin_pat .. [[index \x\{7,}\.\.\x\{7,}.*]] .. '" display')
   execute('syn match diffLine "' .. margin_pat .. [[@@ .*" contained containedin=gitDiff display]])

   execute('syn region gitDiff start=/' .. margin_pat ..
   [[\%(@@ -\)\@=/ end=/]] .. margin_pat ..
   [[\%(diff --git\)\@=/ contains=diffRemoved,diffAdded,diffLine,diffWordsRemoved,diffWordsAdded]])

   set_default_link("gitmessengerHeader", "Identifier")
   set_default_link("gitmessengerHash", "Comment")
   set_default_link("gitmessengerHistory", "Constant")
   set_default_link("gitmessengerEmail", "gitmessengerPopupNormal")
   set_default_link("gitmessengerPopupNormal", "NormalFloat")
   set_default_link("diffOldFile", "diffFile")
   set_default_link("diffNewFile", "diffFile")
   set_default_link("diffIndexLine", "PreProc")
   set_default_link("diffFile", "Type")
   set_default_link("diffRemoved", "Special")
   set_default_link("diffAdded", "Identifier")
   set_default_link("diffWordsRemoved", "diffRemoved")
   set_default_link("diffWordsAdded", "diffAdded")
   set_default_link("diffLine", "Statement")

   api.nvim_buf_set_var(bufnr, "current_syntax", "gitmessengerpopup")
   api.nvim_buf_set_var(bufnr, "__gitmessenger_diff", word_diff and "word" or "none")
end

local function setup(bufnr, word_diff)
   if bufnr == 0 or not api.nvim_buf_is_valid(bufnr) then
      return
   end
   api.nvim_buf_call(bufnr, function()
      setup_in_buffer(bufnr, word_diff)
      return 0
   end)
end

return {
   setup = setup,
   setup_in_buffer = setup_in_buffer,
}
