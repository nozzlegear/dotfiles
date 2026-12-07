-- LSP load state for the statusline.
--
-- nvim has no single "is this server usable" flag, and the wait that matters
-- here has four phases: the client spawning, the client initializing, the
-- workspace loading, and ready. The state below is assembled from these
-- signals:
--   * vim.lsp.start returned a client id   -> spawned ("starting")
--   * LspAttach                            -> initialized
--   * workspace/projectInitializationComplete, or client.progress.pending
--     ($/progress)                         -> still loading ("loading <what>")
--   * vim.lsp.start returned nil, or on_exit with a non-zero code -> failed
--
-- LspAttach alone is not "ready" for Roslyn-family servers: SharpLsp answers
-- semantic requests with nothing between attach and the solution load
-- finishing, and only the non-standard workspace/projectInitializationComplete
-- notification marks the end. FsAutoComplete reports its load through
-- $/progress instead (FCS never emits projectInitializationComplete), so it
-- skips the notification gate and relies on progress alone.
--
-- Rendering must stay cheap: it runs for every statusline repaint, so no
-- filesystem work or config resolution happens there.

local M = {}

local starting = {} -- [bufnr] = { [name] = true }
local attached = {} -- [client_id] = { name, bufs = { [bufnr] = true }, at, project_ready }
local failures = {} -- [bufnr] = { [name] = { text = string, at = integer } }

local FAILURE_TTL = 120 -- seconds a failure stays on the statusline
local PROJECT_LOAD_TIMEOUT = 60 -- stop claiming "loading project" after this long
local TITLE_MAX = 48

-- Servers that signal the end of their workspace load with
-- workspace/projectInitializationComplete (Roslyn family).
local PROJECTINIT_SERVERS = { sharplsp = true }

local function redraw()
    pcall(vim.cmd, "redrawstatus")
end

local function link(name, targets)
    for _, target in ipairs(targets) do
        if vim.fn.hlexists(target) == 1 then
            vim.api.nvim_set_hl(0, name, { link = target, default = true })
            return
        end
    end
end

local function truncate(text)
    text = vim.trim((text:gsub("%s+", " ")))
    if #text > TITLE_MAX then
        text = text:sub(1, TITLE_MAX - 1) .. "…"
    end
    return text
end

local function statusline_bufnr()
    local win = vim.g.statusline_winid
    if win and win ~= 0 and vim.api.nvim_win_is_valid(win) then
        return vim.api.nvim_win_get_buf(win)
    end
    return vim.api.nvim_get_current_buf()
end

local function sorted_keys(t)
    local keys = {}
    for key in pairs(t or {}) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

-- Entries for one buffer, as { highlight group, text } pairs.
local function entries(bufnr)
    local out = {}
    local ready = {}
    local now = os.time()

    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
        ready[client.name] = true
        local record = attached[client.id]
        local title
        if client.progress then
            local _, pending_title = next(client.progress.pending)
            title = pending_title
        end

        if title then
            out[#out + 1] = { "LspStatusLoading", client.name .. " loading: " .. truncate(title) }
        elseif
            record
            and PROJECTINIT_SERVERS[client.name]
            and not record.project_ready
            and now - record.at < PROJECT_LOAD_TIMEOUT
        then
            out[#out + 1] = { "LspStatusLoading", client.name .. " loading project" }
        else
            out[#out + 1] = { "LspStatusReady", client.name }
        end
    end

    for _, name in ipairs(sorted_keys(starting[bufnr])) do
        if not ready[name] then
            out[#out + 1] = { "LspStatusLoading", name .. " starting" }
        end
    end

    local failed = failures[bufnr]
    for _, name in ipairs(sorted_keys(failed)) do
        local record = failed[name]
        if now - record.at > FAILURE_TTL then
            failed[name] = nil
        elseif not ready[name] then
            out[#out + 1] = { "LspStatusFailed", name .. " " .. record.text }
        end
    end

    return out
end

function M.render()
    local ok, rendered = pcall(function()
        local list = entries(statusline_bufnr())
        if #list == 0 then
            return ""
        end

        local parts = { " [" }
        for i, entry in ipairs(list) do
            if i > 1 then
                parts[#parts + 1] = " | "
            end
            parts[#parts + 1] = "%#" .. entry[1] .. "#" .. entry[2] .. "%*"
        end
        parts[#parts + 1] = "]"
        return table.concat(parts)
    end)

    return ok and rendered or ""
end

local function record_failure(bufnr, name, text)
    failures[bufnr] = failures[bufnr] or {}
    failures[bufnr][name] = { text = text, at = os.time() }
    if starting[bufnr] then
        starting[bufnr][name] = nil
    end
end

-- vim.lsp.enable starts clients through vim.lsp.start; its return value is the
-- only synchronous signal that a spawn was attempted and whether it worked.
local function wrap_start()
    local start = vim.lsp.start

    vim.lsp.start = function(config, opts)
        local name = type(config) == "table" and config.name or nil
        local ok, bufnr = pcall(vim._resolve_bufnr, opts and opts.bufnr)
        bufnr = ok and bufnr or nil
        local tracked = name ~= nil and bufnr ~= nil and name ~= ""

        if tracked then
            starting[bufnr] = starting[bufnr] or {}
            starting[bufnr][name] = true
        end

        local client_id = start(config, opts)

        if tracked and not client_id then
            record_failure(bufnr, name, "failed to start (see :LspLog)")
        end

        redraw()
        return client_id
    end
end

local function setup_autocmds()
    local group = vim.api.nvim_create_augroup("LspStatus", { clear = true })

    vim.api.nvim_create_autocmd("LspAttach", {
        group = group,
        callback = function(ev)
            local client = vim.lsp.get_client_by_id(ev.data.client_id)
            if not client then
                return
            end

            local record = attached[client.id]
                or { name = client.name, bufs = {}, at = os.time() }
            record.bufs[ev.buf] = true
            attached[client.id] = record

            if starting[ev.buf] then
                starting[ev.buf][client.name] = nil
            end
            if failures[ev.buf] then
                failures[ev.buf][client.name] = nil
            end

            redraw()
        end,
    })

    vim.api.nvim_create_autocmd("LspDetach", {
        group = group,
        callback = function(ev)
            local record = attached[ev.data.client_id]
            if record then
                record.bufs[ev.buf] = nil
            end
            redraw()
        end,
    })

    vim.api.nvim_create_autocmd("LspProgress", {
        group = group,
        callback = redraw,
    })

    -- Non-standard Roslyn notification; nvim has no default handler, so this
    -- also silences its "no handler found" log line.
    vim.lsp.handlers["workspace/projectInitializationComplete"] = function(_, _, ctx)
        local client_id = ctx and ctx.client_id
        local record = client_id and attached[client_id]
        if record then
            record.project_ready = true
            redraw()
        end
    end

    vim.api.nvim_create_autocmd("BufWipeout", {
        group = group,
        callback = function(ev)
            starting[ev.buf] = nil
            failures[ev.buf] = nil
            for client_id, record in pairs(attached) do
                record.bufs[ev.buf] = nil
                if not next(record.bufs) then
                    attached[client_id] = nil
                end
            end
        end,
    })
end

local function setup_exit_tracking()
    vim.lsp.config("*", {
        on_exit = function(code, signal, client_id)
            local record = attached[client_id]
            attached[client_id] = nil
            if not record then
                return
            end

            -- Same rule nvim uses to decide a client died abnormally: SIGTERM
            -- (15) is how :LspStop and shutdown terminate clients.
            local normal = (code or 0) == 0 and (signal == nil or signal == 0 or signal == 15)
            if normal then
                return
            end

            local text = (code or 0) ~= 0 and ("exited with code %d"):format(code)
                or ("killed by signal %d"):format(signal)
            for bufnr in pairs(record.bufs) do
                record_failure(bufnr, record.name, text)
            end
            redraw()
        end,
    })
end

function M.info()
    local lines = {}

    for _, client in ipairs(vim.lsp.get_clients()) do
        local record = attached[client.id]
        local title
        if client.progress then
            local _, pending_title = next(client.progress.pending)
            title = pending_title
        end
        if
            not title
            and PROJECTINIT_SERVERS[client.name]
            and record
            and not record.project_ready
        then
            title = "project initialization pending"
        end

        local bufs = sorted_keys(client.attached_buffers)
        for i, bufnr in ipairs(bufs) do
            bufs[i] = tostring(bufnr)
        end
        lines[#lines + 1] = ("%s (id %d) buffers %s%s"):format(
            client.name,
            client.id,
            table.concat(bufs, ","),
            title and (" — loading: " .. truncate(title)) or ""
        )
    end

    for _, bufnr in ipairs(sorted_keys(starting)) do
        for _, name in ipairs(sorted_keys(starting[bufnr])) do
            lines[#lines + 1] = ("%s starting, buffer %d"):format(name, bufnr)
        end
    end

    local now = os.time()
    for bufnr, records in pairs(failures) do
        for name, record in pairs(records) do
            if now - record.at <= FAILURE_TTL then
                lines[#lines + 1] = ("%s FAILED, buffer %d: %s"):format(name, bufnr, record.text)
            end
        end
    end

    if #lines == 0 then
        lines[1] = "no LSP clients"
    end

    vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end

function M.setup()
    -- DiagnosticOk exists in nvim 0.11+; the fallbacks keep the segment
    -- readable on older runtimes and on themes that only define Comment.
    link("LspStatusReady", { "DiagnosticOk", "Added", "Comment" })
    link("LspStatusLoading", { "DiagnosticWarn", "Changed" })
    link("LspStatusFailed", { "DiagnosticError", "ErrorMsg" })

    wrap_start()
    setup_autocmds()
    setup_exit_tracking()

    _G.__lsp_status_render = M.render
    vim.o.statusline = "%<%f%h%m%r%{v:lua.__lsp_status_render()}%=%-14.(%l,%c%V%) %P"

    vim.api.nvim_create_user_command("LspStatus", M.info, {
        desc = "Show LSP client load state",
    })
end

return M
