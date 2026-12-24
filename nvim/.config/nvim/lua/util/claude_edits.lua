-- File edits in Claude's chat as it shows them: the tool call, then a diff of each file.
local layout = require("util.claude_layout")

local M = {}

-- Of a Bash command, as in Claude v2.1.357; it also shows two lines at most
local MAX_COMMAND_LENGTH = 160

-- Rows shown of each changed file
local MAX_DIFF_ROWS = 40

--- Diff rows as Claude shows them, and the numbers of added and removed lines
local function diff_rows(hunks)
  local rows, added, removed = {}, 0, 0
  for h, hunk in ipairs(hunks) do
    if h > 1 then
      rows[#rows + 1] = "     ..."
    end
    local old, new = hunk.oldStart, hunk.newStart
    for _, line in ipairs(hunk.lines) do
      local sign = line:sub(1, 1)
      if sign == "-" then
        rows[#rows + 1] = ("%8d %s"):format(old, line)
        old, removed = old + 1, removed + 1
      elseif sign == "+" or sign == " " then
        rows[#rows + 1] = ("%8d %s"):format(new, line)
        new, added = new + 1, added + (sign == "+" and 1 or 0)
        old = old + (sign == " " and 1 or 0)
      end
    end
  end
  if #rows > MAX_DIFF_ROWS then
    local hidden = #rows - MAX_DIFF_ROWS
    rows = vim.list_slice(rows, 1, MAX_DIFF_ROWS)
    rows[#rows + 1] = "     … +" .. layout.count(hidden, "line") .. " (ctrl+o to expand)"
  end
  return rows, added, removed
end

local function command_lines(command, width)
  local shown = table.concat(vim.list_slice(vim.split(command, "\n"), 1, 2), "\n")
  shown = vim.fn.strcharpart(shown, 0, MAX_COMMAND_LENGTH)
  local lines = {}
  for _, line in ipairs(vim.split(shown .. (shown ~= command and "…" or "") .. ")", "\n")) do
    for _, part in ipairs(layout.wrap(line, width - #"● Bash(")) do
      lines[#lines + 1] = (#lines == 0 and "● Bash(" or "      ") .. part
    end
  end
  return lines
end

--- Lines of a tool call that changed files, nil for any other
function M.lines(call, result, cwd, width)
  if type(result) ~= "table" then
    return nil
  end
  local function short(path)
    return cwd and vim.fs.relpath(cwd, path) or vim.fn.fnamemodify(path, ":~")
  end
  if result.bashEditDiff then
    local lines = command_lines(call.input.command, width)
    for _, file in ipairs(result.bashEditDiff.files) do
      local rows, added, removed = diff_rows(file.hunks or {})
      local changes = (added > 0 and " +" .. added or "") .. (removed > 0 and " -" .. removed or "")
      local action = file.created and "Created" or file.deleted and "Deleted" or "Updated"
      lines[#lines + 1] = layout.RESULT .. action .. " " .. short(file.filePath) .. changes
      vim.list_extend(lines, rows)
    end
    return lines
  elseif result.structuredPatch then
    local name = call.name == "Write" and "Write" or "Update"
    local lines = { ("● %s(%s)"):format(name, short(result.filePath)) }
    if result.type == "create" then
      local size = #vim.split(vim.trim(result.content), "\n")
      lines[2] = layout.RESULT .. ("Wrote %s to %s"):format(layout.count(size, "line"), short(result.filePath))
      return lines
    end
    local rows, added, removed = diff_rows(result.structuredPatch)
    lines[2] = layout.RESULT
      .. ("Added %s, removed %s"):format(layout.count(added, "line"), layout.count(removed, "line"))
    return vim.list_extend(lines, rows)
  end
end

return M
