-- Claude Code's chat in a normal buffer over its terminal, at the place Claude was showing.
-- <C-o> (lua/config/keymaps.lua) opens Claude's transcript view, v there runs bin/claude-editor, which calls M.open().
-- The place comes from the view before <C-o>: that one shortens tool output like the file does, the transcript doesn't.
local M = {}

local POLL_MS = 20
local MAX_POLLS = 100

-- Longest time the screen stands still for Claude to react to <C-o>, and then for the buffer to open
local FREEZE_KEY_MS = 300
local FREEZE_OPEN_MS = 1500

-- Bytes compared per row: Claude wraps the file a bit narrower than its screen, so row ends can differ
local KEY_LENGTH = 40

local screens = {} -- terminal buffer -> its rows before <C-o>

local function key(row)
  return (row:sub(1, KEY_LENGTH):gsub("%s+$", ""))
end

local function screen_rows(win)
  local buf = vim.api.nvim_win_get_buf(win)
  return vim.api.nvim_buf_get_lines(buf, vim.fn.line("w0", win) - 1, vim.fn.line("w$", win), true)
end

local function last_rows(term)
  return table.concat(vim.api.nvim_buf_get_lines(term, -4, -1, false), "\n")
end

-- Only the last rows count, as the chat itself can contain this text
local function shows_transcript(term)
  return last_rows(term):find("Showing detailed transcript", 1, true) ~= nil
end

-- Claude clears its screen while an editor runs, then returns to the transcript view
local function editor_closed(term)
  return last_rows(term):find("%S") ~= nil
end

--- Runs `callback` once `ready(term)` holds; gives up after MAX_POLLS
local function when(ready, term, callback)
  local polls = 0
  local function poll()
    polls = polls + 1
    if not vim.api.nvim_buf_is_valid(term) or polls > MAX_POLLS then
      return
    end
    if ready(term) then
      callback()
    else
      vim.defer_fn(poll, POLL_MS)
    end
  end
  vim.defer_fn(poll, POLL_MS)
end

local function send(term, keys)
  vim.fn.chansend(vim.bo[term].channel, keys)
end

--- Line of `lines` that is at the top of `screen` and the first line found on it, nil when nothing matches.
--- Every row votes for where the screen would start; rows found in many places (table borders) count less.
function M.locate(lines, screen)
  local found = {}
  for i, line in ipairs(lines) do
    local k = key(line)
    found[k] = found[k] or {}
    table.insert(found[k], i)
  end
  local votes, first, best = {}, {}, nil
  for row, text in ipairs(screen) do
    local k = key(text)
    local hits = k ~= "" and found[k] or {}
    for _, i in ipairs(hits) do
      local top = i - row + 1
      votes[top] = (votes[top] or 0) + 1 / #hits
      first[top] = first[top] or i
      if not best or votes[top] > votes[best] or (votes[top] == votes[best] and top > best) then
        best = top
      end
    end
  end
  return best, best and first[best]
end

local function map(buf, term)
  local function back()
    vim.api.nvim_win_set_buf(0, term)
    vim.cmd.startinsert()
  end
  vim.keymap.set("n", "q", back, { buffer = buf, desc = "Back to Claude" })
  vim.keymap.set("n", "<C-o>", function()
    back()
    send(term, "\15")
  end, { buffer = buf, desc = "Claude's own transcript view, with full tool output" })

  for lhs, flags in pairs({ ["{"] = "bW", ["}"] = "W" }) do
    vim.keymap.set({ "n", "x" }, lhs, function()
      for _ = 1, vim.v.count1 do
        if vim.fn.search("^❯ ", flags) == 0 and flags == "W" then
          vim.cmd("normal! Gzb") -- past the latest prompt: the end of the chat
          return
        end
      end
      vim.cmd("normal! zt")
    end, { buffer = buf, desc = (flags == "W" and "Next" or "Previous") .. " prompt" })
  end
  require("util.term_yank").map(buf)
end

-- Session file of the Claude process `pid`. Claude's own bookkeeping, so it can be missing
local function session_file(pid)
  local config = vim.env.CLAUDE_CONFIG_DIR or vim.fs.normalize("~/.claude")
  local info = io.open(config .. "/sessions/" .. pid .. ".json")
  if not info then
    return nil
  end
  local id = vim.json.decode(info:read("*a")).sessionId
  info:close()
  return vim.fn.glob(config .. "/projects/*/" .. id .. ".jsonl", true, true)[1]
end

-- Calls `read` with the rest; returns nil and warns with `missing` when Claude's session file can't be read as expected,
-- because the chat is still usable without what comes from there
local function from_session(missing, read, ...)
  local ok, result = pcall(read, ...)
  if ok then
    return result
  end
  vim.notify(missing .. ": can't read Claude's session file\n" .. result, vim.log.levels.WARN)
end

local function show(term, win, lines, screen, pid)
  local wrap_width = math.max(80, vim.api.nvim_win_get_width(win) - 6) -- Claude's own, measured with v2.1.357
  local session = session_file(pid)
  if session then
    local history = require("util.claude_history")
    lines = from_session("Older messages not shown", history.extend, lines, session, wrap_width) or lines
  end

  local buf = vim.api.nvim_create_buf(true, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, true, lines)
  vim.api.nvim_buf_set_name(buf, "claude-transcript-" .. buf)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].claude_wrap_width = wrap_width
  map(buf, term)

  vim.api.nvim_win_set_buf(win, buf)
  -- Same columns and rows as the terminal, so the text doesn't move; wrap for windows narrower than the file
  local wo = vim.wo[win][0]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn = false, false, "no", ""
  wo.wrap, wo.list, wo.scrolloff = true, false, 0
  local top, first = M.locate(lines, screen)
  vim.api.nvim_win_call(win, function()
    vim.fn.winrestview({ topline = math.max(top or #lines, 1), lnum = first or #lines, col = 0 })
  end)
  vim.schedule(function()
    local read_messages = require("util.claude_markdown").read_messages
    local messages = session and from_session("Bold and code not colored", read_messages, session)
    require("util.claude_colors").apply(buf, lines, first or #lines, messages or {})
  end)
end

--- Terminal-mode <C-o>. Claude gets the key as well, so in a dialog it keeps its usual meaning.
function M.on_ctrl_o()
  local term, win = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
  screens[term] = nil
  if require("util.foreground").foreground_comm(term) ~= "claude" or shows_transcript(term) then
    return
  end
  local screen = screen_rows(win)
  when(shows_transcript, term, function()
    screens[term] = screen
    send(term, "v")
  end)
  -- Neovim doesn't redraw during vim.wait(), so what Claude shows until the buffer opens doesn't flash by.
  -- Scheduled, so that Claude gets the key first; in a dialog it doesn't show the transcript, hence the shorter wait.
  vim.schedule(function()
    local asked = vim.wait(FREEZE_KEY_MS, function()
      return screens[term] ~= nil
    end)
    if asked then
      vim.wait(FREEZE_OPEN_MS, function()
        return vim.api.nvim_get_current_buf() ~= term
      end)
    end
  end)
end

--- Called by bin/claude-editor with Claude's pid; anything but "ok" makes it open a nested nvim instead
function M.open(path, pid)
  local term, win = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
  if vim.bo[term].buftype ~= "terminal" then
    return "no terminal"
  end
  local lines = vim.fn.readfile(path)
  local screen = screens[term]
  screens[term] = nil

  if screen then
    show(term, win, lines, screen, pid)
    when(editor_closed, term, function()
      send(term, "q")
    end)
    return "ok"
  end

  -- v pressed in the transcript view: the place has to come from that view
  when(editor_closed, term, function()
    local rows = screen_rows(win)
    if M.locate(lines, rows) then
      return show(term, win, lines, rows, pid)
    end
    -- The screen is all tool output, which the file shortens: go to the prompt it belongs to
    send(term, "{")
    vim.defer_fn(function()
      show(term, win, lines, screen_rows(win), pid)
    end, 200)
  end)
  return "ok"
end

return M
