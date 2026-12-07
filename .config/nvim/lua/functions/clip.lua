local osc52 = require("vim.ui.clipboard.osc52")

local function env_set(name)
  local value = vim.env[name]
  return value ~= nil and value ~= ""
end

local function process_is_remote(pid)
  -- 16 hops is comfortably more than sshd -> shell -> tmux.
  for _ = 1, 16 do
    local out = vim.fn.system({ "ps", "-o", "ppid=", "-o", "comm=", "-p", tostring(pid) })
    if vim.v.shell_error ~= 0 then
      return false
    end

    local ppid, comm = out:match("^%s*(%d+)%s+(.-)%s*$")
    if not comm then
      return false
    end

    if
      comm:find("sshd", 1, true)
      or comm:find("dropbear", 1, true)
      or comm:find("ssh%-session")
      or comm:find("mosh%-server")
    then
      return true
    end

    if ppid == "0" or ppid == "1" then
      return false
    end
    pid = tonumber(ppid)
  end

  return false
end

-- Whether any attached tmux client descends from a remote session.
local function tmux_client_is_remote()
  local out = vim.fn.system({ "tmux", "list-clients", "-F", "#{client_pid}" })
  if vim.v.shell_error ~= 0 then
    return false
  end

  for pid in out:gmatch("%d+") do
    if process_is_remote(tonumber(pid)) then
      return true
    end
  end

  return false
end

-- A tmux pane inherits its environment once, when the pane is created, so the
-- SSH_* variables are stale or missing here even while a remote client is
-- attached. tmux refreshes its session environment on attach (see
-- update-environment), and client process trees are ground truth behind that.
local function attached_over_ssh()
  for _, name in ipairs({ "SSH_CONNECTION", "SSH_CLIENT", "SSH_TTY" }) do
    if env_set(name) then
      return true
    end
  end

  if not env_set("TMUX") or vim.fn.executable("tmux") == 0 then
    return false
  end

  local env = vim.fn.system({ "tmux", "show-environment", "SSH_CONNECTION" })
  if vim.v.shell_error == 0 and env:find("^SSH_CONNECTION=") then
    return true
  end

  return tmux_client_is_remote()
end

-- Copies the visual selection to the clipboard
local function copy_to_clipboard(opts)
  local start_line = opts.line1
  local end_line = opts.line2
  local start_col = vim.fn.col("'<") - 1
  local end_col = vim.fn.col("'>")

  local lines = vim.api.nvim_buf_get_lines(
    0,
    start_line - 1,
    end_line,
    false
  )

  if #lines == 1 then
    lines[1] = lines[1]:sub(start_col + 1, end_col)
  else
    lines[1] = lines[1]:sub(start_col + 1)
    lines[#lines] = lines[#lines]:sub(1, end_col)
  end

  local regtype = vim.fn.visualmode()

  if attached_over_ssh() then
    -- Send OSC 52 directly through Neovim's terminal channel, which iTerm2 will pick up
    osc52.copy("+")(lines)
    vim.notify("Copied via OSC 52")
  else
    -- Use the local clipboard
    vim.fn.setreg("+", lines, regtype)
    vim.notify("Copied to the clipboard")
  end
end

-- Add :Copy and :Clip commands
vim.api.nvim_create_user_command("Copy", copy_to_clipboard, { range = true })
vim.api.nvim_create_user_command("Clip", copy_to_clipboard, { range = true })

-- Also bind this to <leader>y and <leader>c
-- "x" means visual mode only, without some of the quirks of "v" means "select mode" (slightly different and
-- not what most people think of when they want visual mode)
vim.keymap.set("x", "<leader>y", ":Copy<CR>", {
  desc = "Copy selection to clipboard"
})
vim.keymap.set("x", "<leader>c", ":Copy<CR>", {
  desc = "Copy selection to clipboard"
})
