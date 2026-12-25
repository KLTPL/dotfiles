-- Colors rows of Claude's chat by their layout: prompts, tool lines and diffs. Claude writes the chat as plain text, so
-- that is all there is to tell them apart. Groups are defined in util/claude_colors.lua.
local markdown = require("util.claude_markdown")

local M = {}

-- Rows Claude shortened, like "Ran 2 shell commands (ctrl+o to expand)"
local function is_collapsed(line)
  return vim.endswith(line, "(ctrl+o to expand)")
end

local function mark(buf, row, from, to, group, priority)
  vim.api.nvim_buf_set_extmark(buf, markdown.ns, row, from, { end_col = to, hl_group = group, priority = priority })
end

--- Colors the diff or file content below a tool call, from row `i`. Returns the row after it
local function paint_diff(buf, lines, i, path, signs)
  local at, code = { row = {}, col = {} }, {}
  local size, column, sign = 0, nil, nil
  while lines[i] and lines[i]:find("%S") and not lines[i]:find("^  ⎿") do
    local line = lines[i]
    local number = line:match("^(%s+%d+) ") or line:match("^%s+%d+$")
    if number then
      column = #number + 2
      sign = signs and line:sub(column, column) or nil
      if size > 0 then
        code[#code + 1], size = "\n", size + 1
      end
    elseif not column or line:sub(1, column - 1):find("%S") or (signs and line:sub(column, column) ~= sign) then
      -- Neither a line nor its wrapped rest: "… +22 lines", or the gap between two parts of a diff
      column, sign = #line + 1, nil
      mark(buf, i - 1, 0, #line, "ClaudeDim", 100)
    end
    local kind = sign == "+" and "Add" or sign == "-" and "Delete" or nil
    if kind then
      vim.api.nvim_buf_set_extmark(buf, markdown.ns, i - 1, #line:match("^%s*"), {
        end_row = i,
        hl_group = "Claude" .. kind,
        hl_eol = true,
        priority = 100,
      })
      mark(buf, i - 1, 0, column, "Claude" .. kind .. "Mark", 101)
    elseif number and not signs then
      mark(buf, i - 1, 0, #number, "ClaudeDim", 100)
    end
    local start = signs and column + 1 or column
    for k = start, #line do
      size = size + 1
      if kind ~= "Delete" then -- Claude shows removed code without syntax colors
        at.row[size], at.col[size] = i - 1, k - 1
      end
    end
    code[#code + 1] = line:sub(start)
    i = i + 1
  end
  local filetype = path and vim.filetype.match({ filename = path })
  local lang = filetype and vim.treesitter.language.get_lang(filetype)
  if size > 0 and lang and vim.treesitter.language.add(lang) then
    markdown.paint(buf, table.concat(code), lang, at)
  end
  return i
end

--- Name and arguments of the tool call that starts in `line`, if any
function M.tool_call(line)
  return line:match("^● ([%w_:. -]+)%((.*)")
end

--- Colors the rows `from`..`to`, one block of the chat, by their layout
function M.paint(buf, lines, from, to)
  local path = nil
  local i = from
  while i <= to do
    local line = lines[i]
    local tool, args = M.tool_call(line)
    local result = line:match("^  ⎿[%s\u{00a0}]*(.*)")
    if vim.startswith(line, "❯ ") then
      local last = i
      for n = i + 1, to do
        if lines[n]:find("^  ⎿") or is_collapsed(lines[n]) then
          break
        elseif lines[n]:find("%S") then
          last = n
        end
      end
      for n = i, last do
        vim.api.nvim_buf_set_extmark(buf, markdown.ns, n - 1, 0, { line_hl_group = "ClaudePrompt", priority = 100 })
        mark(buf, n - 1, 0, #lines[n], "ClaudeText", 100)
      end
      mark(buf, i - 1, 0, #"❯", "ClaudeDim", 101)
      i = last
    elseif tool then
      path = args:match("^(.-)%)?$")
      mark(buf, i - 1, 0, #"●", "ClaudeToolMark", 100)
      mark(buf, i - 1, #"● ", #"● " + #tool, "ClaudeBold", 100)
    elseif vim.startswith(line, "● ") then
      mark(buf, i - 1, 0, #"●", "ClaudeText", 100)
    elseif result then
      mark(buf, i - 1, 0, #"  ⎿", "ClaudeDim", 100)
      local action, file = result:match("^(%u%l+) (.-) [+-]%d+")
      local bash_edit = action == "Updated" or action == "Created" or action == "Deleted"
      path = bash_edit and file or path
      local signs = bash_edit or result:find("^Added %d") or result:find("^Removed %d")
      if signs or result:find("^Wrote %d") then
        for first, last in line:gmatch("()%d+()") do
          mark(buf, i - 1, first - 1, last - 1, "ClaudeBold", 100)
        end
        i = paint_diff(buf, lines, i + 1, path, signs and true or false) - 1
      end
    elseif line:find("^%S") then
      mark(buf, i - 1, 0, #line, "ClaudeDim", 100)
    end
    if is_collapsed(line) then
      mark(buf, i - 1, 0, #line, "ClaudeDim", 100)
    end
    i = i + 1
  end
end

return M
