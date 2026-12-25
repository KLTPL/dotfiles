-- Reads the .jsonl file Claude Code keeps of a session. Its format is internal to Claude, so any part can be missing.
local M = {}

--- Session file of the Claude process `pid`, nil if unknown
function M.path(pid)
  local config = vim.env.CLAUDE_CONFIG_DIR or vim.fs.normalize("~/.claude")
  local info = io.open(config .. "/sessions/" .. pid .. ".json")
  if not info then
    return nil
  end
  local id = vim.json.decode(info:read("*a")).sessionId
  info:close()
  return vim.fn.glob(config .. "/projects/*/" .. id .. ".jsonl", true, true)[1]
end

-- `line` with the values of `field` emptied. Values with an escaped quote stay, so the JSON remains valid.
local function empty(line, field)
  local parts, from, at = {}, 1, 1
  while true do
    local _, start = line:find(field, at, true)
    local stop = start and line:find('"', start + 1, true)
    if not stop then
      break
    end
    if line:sub(stop - 1, stop - 1) ~= "\\" then
      parts[#parts + 1] = line:sub(from, start)
      from = stop
    end
    at = stop + 1
  end
  parts[#parts + 1] = line:sub(from)
  return table.concat(parts)
end

--- Rows of the session file `path` that contain `text`, oldest first. `size`: only from that many bytes at its end.
--- Without pictures: they can be most of the file, and decoding them takes most of the time.
function M.rows(path, text, size)
  local file = assert(io.open(path))
  if size and file:seek("end") > size then
    file:seek("end", -size)
    file:read("*l") -- the rest of a row
  else
    file:seek("set")
  end
  local rows = {}
  for line in file:lines() do
    if line:find(text, 1, true) then
      line = empty(empty(line, '"data":"'), '"base64":"')
      rows[#rows + 1] = vim.json.decode(line, { luanil = { object = true, array = true } })
    end
  end
  file:close()
  return rows
end

return M
