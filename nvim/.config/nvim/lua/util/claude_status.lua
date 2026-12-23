-- Shows which Claude Code terminal needs attention: icon in bufferline, bell in the window title, desktop alert.
-- Claude's hooks report state through claude/.claude/hooks/nvim-status.sh. A mark stays until its terminal is viewed.
local M = {}

local ICONS = {
  needs = { icon = "\u{F009A}", hl = "DiagnosticWarn" }, -- nf-md-bell
  done = { icon = "\u{F05E0}", hl = "DiagnosticOk" }, -- nf-md-check_circle
}

local focused = true

-- Icon for a marked terminal, nil when it needs nothing
function M.icon(buf)
  return ICONS[vim.b[buf].claude_status]
end

-- Used by 'titlestring' (config/options.lua)
function M.title_prefix()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.b[buf].claude_status == "needs" then
      return "🔔 "
    end
  end
  return ""
end

local function set(buf, status)
  if vim.b[buf].claude_status == status then
    return
  end
  vim.b[buf].claude_status = status
  require("bufferline.ui").refresh()
  vim.o.titlestring = vim.o.titlestring -- re-evaluates the title now
end

-- Buffers on screen. Skips hidden floats: util/term_size.lua keeps one for every running Claude.
local function visible_bufs()
  local bufs = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if not vim.api.nvim_win_get_config(win).hide then
      bufs[#bufs + 1] = vim.api.nvim_win_get_buf(win)
    end
  end
  return bufs
end

local function is_viewed(buf)
  return focused and vim.list_contains(visible_bufs(), buf)
end

local function parent_pid(pid)
  local stat = io.open("/proc/" .. pid .. "/stat")
  if not stat then
    return nil
  end
  local line = stat:read("*l")
  stat:close()
  return tonumber(line:match(".*%) %S+ (%d+)"))
end

-- Terminal whose job is an ancestor of `pid`, so Claude is found also when started from a shell
local function find_terminal(pid)
  local by_job = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local job = vim.b[buf].terminal_job_pid
    if job then
      by_job[job] = buf
    end
  end
  while pid and pid > 1 do
    if by_job[pid] then
      return by_job[pid]
    end
    pid = parent_pid(pid)
  end
end

local function alert(buf)
  local project = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
  vim.system({
    "notify-send",
    "--app-name=Claude Code",
    "--icon=dialog-question",
    "Claude needs you: " .. project,
    vim.b[buf].term_name or "claude",
  })
end

-- Called by the hook script. `status`: "needs", "done" or "working"
function M.on_event(status, pid)
  local buf = find_terminal(pid)
  if not buf then
    return ""
  end
  if status == "working" then
    set(buf, nil)
  elseif not is_viewed(buf) and vim.b[buf].claude_status ~= "needs" then
    set(buf, status)
    if status == "needs" then
      alert(buf)
    end
  end
  return ""
end

function M.setup()
  local group = vim.api.nvim_create_augroup("claude_status", { clear = true })
  local function clear_viewed()
    for _, buf in ipairs(visible_bufs()) do
      set(buf, nil)
    end
  end

  vim.api.nvim_create_autocmd("FocusLost", {
    group = group,
    desc = "Mark Claude terminals even when visible, since nobody is looking",
    callback = function()
      focused = false
    end,
  })
  vim.api.nvim_create_autocmd("FocusGained", {
    group = group,
    desc = "Clear marks of the Claude terminals now in view",
    callback = function()
      focused = true
      clear_viewed()
    end,
  })
  vim.api.nvim_create_autocmd({ "BufWinEnter", "BufEnter", "TabEnter" }, {
    group = group,
    desc = "Clear marks of the Claude terminals now in view",
    callback = function()
      if focused then
        clear_viewed()
      end
    end,
  })
end

return M
