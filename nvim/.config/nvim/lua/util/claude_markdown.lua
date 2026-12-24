-- Colors Claude's messages in the chat buffer (util/claude_colors.lua). That buffer is plain text; the Markdown behind it
-- is in the session's .jsonl file. Its format is internal to Claude: if it changes, only these colors are lost.
local M = {}

M.ns = vim.api.nvim_create_namespace("claude_colors")

-- Letters and digits compared to find the Markdown of a message
local KEY_LENGTH = 40

-- Rows that are enough to get them from a shown message
local KEY_ROWS = 30

-- Claude's look of what nvim's Markdown queries capture; groups are defined in util/claude_colors.lua
local MARKDOWN = {
  ["markup.raw"] = "ClaudeCode",
  ["markup.strong"] = "ClaudeBold",
  ["markup.italic"] = "ClaudeItalic",
  ["markup.quote"] = "ClaudeItalic",
  ["markup.heading.1"] = "ClaudeTitle",
  ["markup.heading.2"] = "ClaudeBold",
  ["markup.heading.3"] = "ClaudeBold",
  ["markup.heading.4"] = "ClaudeBold",
}

local function group_for(capture, lang, code)
  if lang ~= "markdown" and lang ~= "markdown_inline" then
    return capture:find("^_") == nil and capture:find("spell") == nil and "@" .. capture .. "." .. lang or nil
  end
  -- Claude colors a code block as a whole only when it has no language
  if capture == "markup.raw.block" then
    return code:find("^%s*```%s*\n") and "ClaudeCode" or nil
  end
  return MARKDOWN[capture]
end

--- Highlights `text` with treesitter. `at.row[i]`, `at.col[i]`: where byte i of `text` is in the buffer, if anywhere
function M.paint(buf, text, lang, at)
  local parser = vim.treesitter.get_string_parser(text, lang)
  parser:parse(true)
  parser:for_each_tree(function(tree, ltree)
    local query = vim.treesitter.query.get(ltree:lang(), "highlights")
    if not query then
      return
    end
    for id, node in query:iter_captures(tree:root(), text) do
      local _, _, from, _, _, to = node:range(true)
      local group = group_for(query.captures[id], ltree:lang(), text:sub(from + 1, to))
      local first, last = {}, {}
      for i = from + 1, group and to or from do
        local row, col = at.row[i], at.col[i]
        if row then
          first[row] = math.min(first[row] or col, col)
          last[row] = math.max(last[row] or col, col)
        end
      end
      for row, col in pairs(first) do
        vim.api.nvim_buf_set_extmark(buf, M.ns, row, col, { end_col = last[row] + 1, hl_group = group, priority = 110 })
      end
    end
  end)
end

--- Visible characters of the rows `from`..`to` (1-based) in reading order, so table cells one after another
local function read_chars(lines, from, to)
  local chars, rows, cols = {}, {}, {}
  local function add(row, col, char)
    if char:find("%S") and char ~= "\u{00a0}" then
      local n = #chars + 1
      chars[n], rows[n], cols[n] = char, row, col
    end
  end

  local cells = {} -- of the current table row, which can span several lines
  for i = from, to do
    local line = lines[i]
    if line:find("^%s*┌") or line:find("^%s*├") or line:find("^%s*└") then
      for _, cell in ipairs(cells) do
        for _, c in ipairs(cell) do
          add(unpack(c))
        end
      end
      cells = {}
    else
      local column = line:find("^%s*│") and 0
      local starts = vim.str_utf_pos(line)
      for n, start in ipairs(starts) do
        local char = line:sub(start, (starts[n + 1] or #line + 1) - 1)
        if not column then
          add(i - 1, start - 1, char)
        elseif char == "│" then
          column = column + 1
          cells[column] = cells[column] or {}
        elseif column > 0 then
          table.insert(cells[column], { i - 1, start - 1, char })
        end
      end
    end
  end
  return chars, rows, cols
end

--- Colors a message: its Markdown and the shown text differ only by markup, so a character diff pairs them up
function M.paint_message(buf, lines, from, to, markdown)
  local shown, rows, cols = read_chars(lines, from, to)
  local source, starts = {}, {}
  local utf = vim.str_utf_pos(markdown)
  for n, start in ipairs(utf) do
    local char = markdown:sub(start, (utf[n + 1] or #markdown + 1) - 1)
    if char:find("%S") then
      source[#source + 1], starts[#starts + 1] = char, start
    end
  end

  local hunks =
    vim.text.diff(table.concat(source, "\n") .. "\n", table.concat(shown, "\n") .. "\n", { result_type = "indices" })
  local at = { row = {}, col = {} }
  local a, b = 1, 1
  local function pair_until(stop)
    while a < stop do
      for k = 0, #source[a] - 1 do
        at.row[starts[a] + k], at.col[starts[a] + k] = rows[b], cols[b] + k
      end
      a, b = a + 1, b + 1
    end
  end
  for _, h in ipairs(hunks) do
    -- For an empty side, the index is the one before the change
    pair_until(h[2] == 0 and h[1] + 1 or h[1])
    a = a + h[2]
    b = (h[4] == 0 and h[3] + 1 or h[3]) + h[4]
  end
  pair_until(#source + 1)
  M.paint(buf, markdown, "markdown", at)
end

-- Letters and digits a message starts with, the same in Markdown and as shown
local function key(text)
  return (text:gsub("[%s%p]", ""):sub(1, KEY_LENGTH))
end

--- Markdown of Claude's messages in the session file, by key(), oldest first. Those ending in "· summary" on screen are
--- saved as thinking.
function M.read_messages(path)
  local messages = {}
  for line in io.lines(path) do
    local is_message = line:find('"type":"text"', 1, true) or line:find('"type":"thinking"', 1, true)
    if is_message and line:find('"type":"assistant"', 1, true) then
      for _, block in ipairs(vim.json.decode(line).message.content) do
        local text = block.text or block.thinking or ""
        if text ~= "" then
          local k = key(text)
          messages[k] = messages[k] or {}
          table.insert(messages[k], text)
        end
      end
    end
  end
  return messages
end

--- Takes the Markdown of the message shown in the rows `from`..`to` out of `messages`
function M.take(messages, lines, from, to)
  local chars = read_chars(lines, from, math.min(to, from + KEY_ROWS))
  return table.remove(messages[key(table.concat(chars, "", 2))] or {}) -- 2: without the bullet
end

return M
