-- Messages from before a compaction. Claude leaves them out of the file that becomes the chat buffer
-- (util/claude_transcript.lua), but keeps them in the session's .jsonl file, whose format is internal to Claude.
local edits = require("util.claude_edits")
local layout = require("util.claude_layout")

local M = {}

-- Bytes of a message compared to see whether it is in the file already
local KEY_LENGTH = 40

--- Rows of the session from before its last compaction, oldest first, and the results of its tools by call id
local function read(path)
  local rows, index, results, boundary = {}, {}, {}, nil
  for line in io.lines(path) do
    if line:find('"uuid":"', 1, true) then
      local row = vim.json.decode(line, { luanil = { object = true, array = true } })
      rows[#rows + 1] = row
      index[row.uuid] = #rows
      boundary = row.subtype == "compact_boundary" and row or boundary
      if row.toolUseResult then
        for _, block in ipairs(row.message.content) do
          results[block.tool_use_id or ""] = row.toolUseResult
        end
      end
    end
  end
  if not boundary then
    return {}, results
  end

  -- Claude still has the last messages before a compaction ("preserved"), so those are in its file
  local kept = (boundary.compactMetadata or {}).preservedSegment
  local stop = kept and index[kept.headUuid] or index[boundary.uuid]
  -- Follow the parents back, as rows left behind by a rewind are not part of the chat. Tool calls made at the same time
  -- are siblings, but share the message id.
  local used, messages = {}, {}
  local uuid = kept and rows[stop].parentUuid or boundary.logicalParentUuid
  while uuid and index[uuid] and not used[uuid] do
    local row = rows[index[uuid]]
    used[uuid] = true
    messages[row.message and row.message.id or ""] = true
    uuid = row.parentUuid or row.logicalParentUuid
  end
  local older = {}
  for i = 1, stop - 1 do
    local row = rows[i]
    if used[row.uuid] or (row.type == "assistant" and messages[row.message.id]) then
      older[#older + 1] = row
    end
  end
  return older, results
end

--- Lines for something the user typed, nil for what Claude adds to the conversation itself
local function prompt_lines(text, width)
  local name, args =
    text:match("<command%-name>(.-)</command%-name>"), text:match("<command%-args>(.-)</command%-args>")
  local output = text:match("^%s*<local%-command%-stdout>(.-)</local%-command%-stdout>")
  local first, rest = "❯ ", "  "
  if name then
    text = name .. " " .. (args or "")
  elseif output then
    text, first, rest = output:gsub("\27%[[%d;]*m", ""), layout.RESULT, "     "
  elseif text:find("^%[Request interrupted") then
    text, first = "Interrupted", layout.RESULT
  else
    text = text:gsub("</?pasted_content[^>]*>", ""):gsub("<system%-reminder>.-</system%-reminder>", "")
  end
  text = vim.trim(text):gsub("\n%s*\n%s*\n", "\n\n")
  if text == "" or text:find("^<[%l-]+>") then
    return nil
  end
  local lines = {}
  for _, line in ipairs(vim.split(text, "\n")) do
    for _, part in ipairs(layout.wrap(line, width - #rest)) do
      lines[#lines + 1] = #lines == 0 and first .. part or part ~= "" and rest .. part or ""
    end
  end
  return lines
end

--- Chat rows as blocks of lines
local function draw(rows, results, width)
  local blocks, calls = {}, {}
  local function add(lines)
    blocks[#blocks + 1] = lines
  end
  -- Calls between two messages become one line, like "Read 1 file, ran 2 shell commands"
  local function add_calls()
    local parts = {}
    local function part(name, format, one, many)
      parts[#parts + 1] = calls[name] and format:format(layout.count(calls[name], one, many))
      calls[name] = nil
    end
    part("Grep", "searched for %s", "pattern")
    part("Read", "read %s", "file")
    part("Bash", "ran %s", "shell command")
    for name, n in vim.spairs(calls) do
      parts[#parts + 1] = ("called %s %s"):format(name, layout.count(n, "time"))
    end
    if #parts > 0 then
      local text = table.concat(parts, ", ")
      add({ "  " .. text:sub(1, 1):upper() .. text:sub(2) .. " (ctrl+o to expand)" })
    end
    calls = {}
  end
  local function add_message(text, suffix)
    if vim.trim(text) ~= "" then
      add_calls()
      local lines = layout.markdown(vim.trim(text) .. suffix, width - 2)
      for i, line in ipairs(lines) do
        lines[i] = i == 1 and "● " .. line or line ~= "" and "  " .. line or ""
      end
      add(lines)
    end
  end
  local function add_prompt(text)
    local lines = prompt_lines(text, width)
    if lines then
      add_calls()
      add(lines)
    end
  end

  for _, row in ipairs(rows) do
    local content = row.message and row.message.content or row.content
    if row.type == "assistant" then
      for _, block in ipairs(content) do
        if block.type == "text" then
          add_message(block.text, "")
        elseif block.type == "thinking" then
          add_message(block.thinking, " ·\u{00a0}summary")
        elseif block.type == "tool_use" then
          local edit = edits.lines(block, results[block.id], row.cwd, width)
          if edit then
            add_calls()
            add(edit)
          else
            calls[block.name] = (calls[block.name] or 0) + 1
          end
        end
      end
    elseif row.type == "user" and not row.isMeta and not row.isCompactSummary then
      local text = content
      if type(content) == "table" then
        text = ""
        for _, block in ipairs(content) do
          text = text .. (block.type == "text" and block.text or "")
        end
      end
      add_prompt(text)
    elseif row.type == "attachment" and row.attachment.type == "queued_command" and row.attachment.humanTurn then
      add_prompt(row.attachment.prompt)
    elseif row.subtype == "local_command" then
      add_prompt(content)
    elseif row.subtype == "compact_boundary" then
      add_calls()
      add({ "∷ Conversation compacted" })
    end
  end
  add_calls()
  return blocks
end

local function key(line)
  return (vim.startswith(line, "● ") or vim.startswith(line, "❯ ")) and line:sub(1, KEY_LENGTH) or nil
end

--- Number of `blocks` before those that are in `lines` already, as when Claude has run since before the compaction.
--- `lines` is the end of the chat, so the first message of it that is also in `blocks` shows where it starts.
local function count_missing(blocks, lines)
  local present = {}
  for _, line in ipairs(lines) do
    present[key(line) or ""] = true
  end
  -- Messages by key, false for a repeated one. Those followed by messages that `lines` lacks can't be its start.
  local starts, hits, total = {}, 0, 0
  for i = #blocks, 1, -1 do
    local k = key(blocks[i][1])
    if k then
      total = total + 1
      hits = hits + (present[k] and 1 or 0)
      local distinctive = #k == KEY_LENGTH or hits >= 3 -- a single "yes" can be in both parts
      starts[k] = starts[k] == nil and distinctive and hits * 2 > total and i
    end
  end

  local seen = {}
  for _, line in ipairs(lines) do
    local i = starts[key(line) or ""]
    if i then
      -- Shorter and repeated messages above it
      while i > 1 and (seen[blocks[i - 1][1]] or 0) > 0 do
        i = i - 1
        seen[blocks[i][1]] = seen[blocks[i][1]] - 1
      end
      return i - 1
    end
    seen[line] = (seen[line] or 0) + 1
  end
  return #blocks
end

--- `lines` of Claude's file, with the older messages of the session file `path` before them. Wrapped at `width`
function M.extend(lines, path, width)
  local rows, results = read(path)
  local blocks = draw(rows, results, width)
  local missing = count_missing(blocks, lines)
  if missing == 0 then
    return lines
  end

  local start = 1 -- below Claude's logo and notices
  while lines[start] and not key(lines[start]) and not vim.startswith(lines[start], "∷ ") do
    start = start + 1
  end
  local out = vim.list_slice(lines, 1, start - 1)
  for i = 1, missing do
    -- Output of a command belongs to the line above it
    if vim.startswith(blocks[i][1], "  ⎿") and out[#out] == "" then
      out[#out] = nil
    end
    vim.list_extend(out, blocks[i])
    out[#out + 1] = ""
  end
  local marked = vim.iter(lines):any(function(line)
    return vim.startswith(line, "∷ ")
  end)
  if not marked then
    vim.list_extend(out, { "∷ Conversation compacted", "" })
  end
  return vim.list_extend(out, lines, start)
end

return M
