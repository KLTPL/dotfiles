-- Completes the chat buffer of util/claude_transcript.lua from Claude's session file: colors for what is on the screen
-- right away, then the messages from before a compaction, which take longer to read in a long chat.
local colors = require("util.claude_colors")
local markdown = require("util.claude_markdown")
local session = require("util.claude_session")

local M = {}

-- Read from the end of the session file before the buffer shows, for the messages on the screen
local RECENT_BYTES = 8 * 1024 * 1024

local RETRY_MS = 50

local function warn(err)
  vim.notify("Older messages not shown: can't read Claude's session file\n" .. err, vim.log.levels.WARN)
end

-- Puts the lines `older` below row `at` without moving what is on the screen
local function insert(buf, older, at)
  local views = {}
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    views[win] = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, at, at, true, older)
  vim.bo[buf].modifiable = false
  for win, view in pairs(views) do
    view.topline = view.topline > at and view.topline + #older or view.topline
    view.lnum = view.lnum > at and view.lnum + #older or view.lnum
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview(view)
    end)
  end
end

--- Runs `callback` once lines can be added to `buf`: during a selection or a search they would move its start
local function when_ready(buf, callback)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  elseif vim.api.nvim_get_current_buf() ~= buf or vim.api.nvim_get_mode().mode == "n" then
    callback()
  else
    vim.defer_fn(function()
      when_ready(buf, callback)
    end, RETRY_MS)
  end
end

--- Colors the chat `lines` in `buf` and adds what they lack from the session file `path`, if known.
--- `width`: columns the older messages are wrapped at
function M.load(buf, lines, path, width)
  local messages, stop = {}, nil
  if path then
    -- Claude's session file is internal, and the chat is usable without what comes from it
    local ok, err = pcall(function()
      local rows = session.rows(path, '"uuid":"', RECENT_BYTES)
      messages, stop = markdown.messages(rows), rows[1] and rows[1].uuid
    end)
    if not ok then
      warn(err)
      path = nil
    end
  end
  local chat = colors.start(buf, lines, messages)
  if not path then
    return
  end

  local script = vim.fn.stdpath("config") .. "/bin/claude-older.lua"
  local input = vim.mpack.encode({ path = path, lines = lines, width = width, stop = stop })
  local job = vim.system({ vim.v.progpath, "-l", script }, { stdin = input }, function(out)
    vim.schedule(function()
      when_ready(buf, function()
        if out.code ~= 0 then
          return warn(out.stderr)
        end
        local result = vim.mpack.decode(out.stdout)
        insert(buf, result.older, result.at)
        colors.add(chat, result.older, result.at, result.messages)
      end)
    end)
  end)
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    callback = function()
      job:kill("sigkill") -- it only reads, and doesn't react to others while its script runs
    end,
  })
end

return M
