-- Colors for the chat buffer of util/claude_transcript.lua, block by block as they come on the screen: rows by their
-- layout (util/claude_rows.lua), messages also from their Markdown (util/claude_markdown.lua).
local markdown = require("util.claude_markdown")
local rows = require("util.claude_rows")

local M = {}

-- Time per step, so a long chat doesn't block Neovim
local STEP_MS = 10

-- Rows above and below the screen that are colored in advance
local MARGIN = 200

-- Values of Claude's dark theme
local GROUPS = {
  ClaudeCode = { fg = "#b1b9f9" },
  ClaudeDim = { fg = "#a8a8a8" },
  ClaudePrompt = { bg = "#323232" },
  ClaudeText = { fg = "#ffffff" },
  ClaudeToolMark = { fg = "#4eba65" },
  ClaudeAdd = { fg = "#f8f8f2", bg = "#022800" },
  ClaudeAddMark = { fg = "#78e178" },
  ClaudeDelete = { fg = "#f8f8f2", bg = "#3d0100" },
  ClaudeDeleteMark = { fg = "#e17373" },
  ClaudeBold = { bold = true },
  ClaudeItalic = { italic = true },
  ClaudeTitle = { bold = true, italic = true, underline = true },
}

--- Blocks of the chat: a row at the left edge and those below it. `offset`: rows above `lines` in the buffer
local function split(lines, offset)
  local blocks = {}
  for i, line in ipairs(lines) do
    if i == 1 or line:find("^%S") then
      local is_message = vim.startswith(line, "● ") and not rows.tool_call(line)
      blocks[#blocks + 1] = { from = offset + i, is_message = is_message }
    end
    blocks[#blocks].to = offset + i
  end
  return blocks
end

--- First and last block with rows in `from`..`to`
local function blocks_between(chat, from, to)
  local first, last = #chat.blocks, 1
  for n, block in ipairs(chat.blocks) do
    if block.from <= to and block.to >= from then
      first, last = math.min(first, n), math.max(last, n)
    end
  end
  return first, last
end

--- Finds the Markdown of the messages in blocks `last`..`first`. From the end, as a chat can lack its oldest messages
local function find_sources(chat, last, first, pause)
  for n = last, first, -1 do
    local block = chat.blocks[n]
    if block.is_message and not block.searched then
      block.source = markdown.take(chat.messages, chat.lines, block.from, block.to)
      block.found = block.source ~= nil
      block.searched = true
      pause()
    end
  end
end

local function paint_block(chat, block)
  if not block.layout_done then
    rows.paint(chat.buf, chat.lines, block.from, block.to)
    block.layout_done = true
  end
  if block.source then
    markdown.paint_message(chat.buf, chat.lines, block.from, block.to, block.source)
    block.source = nil
  end
end

--- Colors the rows on the screen before this returns, then in steps those close to it, so that scrolling stays smooth.
--- A jump can pass many pages and shouldn't wait for each, so after one the screen is done in steps, too.
local function paint(chat)
  local win = vim.fn.win_findbuf(chat.buf)[1]
  local from, to = vim.fn.line("w0", win), vim.fn.line("w$", win)
  local jumped = chat.top and math.abs(from - chat.top) > to - from
  chat.top = from
  local function run(pause)
    local pause_on_screen = jumped and pause or function() end
    local first, last = blocks_between(chat, from, to)
    find_sources(chat, #chat.blocks, first, pause_on_screen)
    for n = first, last do
      paint_block(chat, chat.blocks[n])
      pause_on_screen()
    end

    local top, bottom = blocks_between(chat, from - MARGIN, to + MARGIN)
    find_sources(chat, first - 1, top, pause)
    for distance = 1, math.max(first - top, bottom - last) do
      for _, n in ipairs({ first - distance, last + distance }) do
        if n >= top and n <= bottom then
          paint_block(chat, chat.blocks[n])
          pause()
        end
      end
    end
    find_sources(chat, top - 1, 1, pause)
  end

  local stop
  local thread = coroutine.create(function()
    run(function()
      if vim.uv.hrtime() > stop then
        coroutine.yield()
      end
    end)
  end)
  chat.thread = thread
  local function step()
    if chat.thread ~= thread or not vim.api.nvim_buf_is_valid(chat.buf) then
      return -- another paint() took over, or the chat is closed
    end
    stop = vim.uv.hrtime() + STEP_MS * 1e6
    local ok, err = coroutine.resume(thread)
    if not ok then
      error(debug.traceback(thread, err))
    elseif coroutine.status(thread) ~= "dead" then
      vim.defer_fn(step, 1)
    end
  end
  step()
end

--- Colors the chat `lines` in `buf`: what is on the screen right away, the rest once it is close to it. `messages`: from
--- util/claude_markdown.lua. Returns the chat for add().
function M.start(buf, lines, messages)
  for name, attrs in pairs(GROUPS) do
    vim.api.nvim_set_hl(0, name, attrs)
  end
  local chat = { buf = buf, lines = lines, messages = messages, blocks = split(lines, 0) }
  paint(chat)
  vim.api.nvim_create_autocmd("WinScrolled", { -- comes before Neovim draws the new rows
    buffer = buf,
    callback = function()
      paint(chat)
    end,
  })
  return chat
end

--- Same for `older` lines that were added to the buffer below row `at`, and `messages` older than the known ones
function M.add(chat, older, at, messages)
  local above, below = {}, {}
  for _, block in ipairs(chat.blocks) do
    if block.from <= at then
      above[#above + 1] = block
    else
      block.from, block.to = block.from + #older, block.to + #older
      below[#below + 1] = block
    end
    block.searched = block.found -- the others can be among the older messages
  end
  chat.blocks = vim.list_extend(vim.list_extend(above, split(older, at)), below)
  local lines = vim.list_extend(vim.list_slice(chat.lines, 1, at), older)
  chat.lines = vim.list_extend(lines, chat.lines, at + 1)
  for key, texts in pairs(messages) do
    chat.messages[key] = vim.list_extend(texts, chat.messages[key] or {})
  end
  chat.top = nil -- the rows moved, not the screen
  paint(chat)
end

return M
