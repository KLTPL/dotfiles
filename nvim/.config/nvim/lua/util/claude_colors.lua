-- Colors for the chat buffer of util/claude_transcript.lua. Claude writes that file as plain text, so prompts, tool
-- lines and diffs are recognized by their layout; messages are colored from their Markdown (util/claude_markdown.lua).
local markdown = require("util.claude_markdown")

local M = {}

-- Time per step, so a long chat doesn't block Neovim
local STEP_MS = 10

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

-- Rows Claude shortened, like "Ran 2 shell commands (ctrl+o to expand)"
local function is_collapsed(line)
  return vim.endswith(line, "(ctrl+o to expand)")
end

local function mark(buf, row, from, to, group, priority)
  vim.api.nvim_buf_set_extmark(buf, markdown.ns, row, from, { end_col = to, hl_group = group, priority = priority })
end

--- Diff or file content below a tool call, from row `i`. Returns the row after it and a job that colors its syntax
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
  if size == 0 or not lang or not vim.treesitter.language.add(lang) then
    return i
  end
  return i, function()
    markdown.paint(buf, table.concat(code), lang, at)
  end
end

--- Colors what the layout tells; returns { row, job } for the slower parts
local function paint_layout(buf, lines, messages)
  local jobs, blocks, path = {}, {}, nil
  local i = 1
  while i <= #lines do
    local line = lines[i]
    local tool, args = line:match("^● ([%w_:. -]+)%((.*)")
    local result = line:match("^  ⎿[%s\u{00a0}]*(.*)")
    if vim.startswith(line, "❯ ") then
      local last = i
      for n = i + 1, #lines do
        if lines[n]:find("^%S") or lines[n]:find("^  ⎿") or is_collapsed(lines[n]) then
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
      blocks[#blocks + 1] = i
    elseif result then
      mark(buf, i - 1, 0, #"  ⎿", "ClaudeDim", 100)
      local action, file = result:match("^(%u%l+) (.-) [+-]%d+")
      local bash_edit = action == "Updated" or action == "Created" or action == "Deleted"
      path = bash_edit and file or path
      local signs = bash_edit or result:find("^Added %d") or result:find("^Removed %d")
      if signs or result:find("^Wrote %d") then
        for from, to in line:gmatch("()%d+()") do
          mark(buf, i - 1, from - 1, to - 1, "ClaudeBold", 100)
        end
        local next_row, job = paint_diff(buf, lines, i + 1, path, signs and true or false)
        jobs[#jobs + 1] = job and { i, job }
        i = next_row - 1
      end
    elseif line:find("^%S") then
      mark(buf, i - 1, 0, #line, "ClaudeDim", 100)
    end
    if is_collapsed(line) then
      mark(buf, i - 1, 0, #line, "ClaudeDim", 100)
    end
    i = i + 1
  end

  -- From the end, as a resumed chat lacks its oldest messages
  for n = #blocks, 1, -1 do
    local from = blocks[n]
    local to = from
    while lines[to + 1] and not lines[to + 1]:find("^%S") do
      to = to + 1
    end
    local source = markdown.take(messages, lines, from, to)
    if source then
      jobs[#jobs + 1] = {
        from,
        function()
          markdown.paint_message(buf, lines, from, to, source)
        end,
      }
    end
  end
  return jobs
end

--- Colors the chat `lines` in `buf`: what is on the screen around row `near` right away, the rest in steps. `messages`: from util/claude_markdown.lua
function M.apply(buf, lines, near, messages)
  for name, attrs in pairs(GROUPS) do
    vim.api.nvim_set_hl(0, name, attrs)
  end
  local jobs = paint_layout(buf, lines, messages)
  table.sort(jobs, function(a, b)
    return math.abs(a[1] - near) < math.abs(b[1] - near)
  end)
  local n = 1
  local function step()
    local stop = vim.uv.hrtime() + STEP_MS * 1e6
    while vim.api.nvim_buf_is_valid(buf) and jobs[n] do
      jobs[n][2]()
      n = n + 1
      local visible = jobs[n] and math.abs(jobs[n][1] - near) <= vim.o.lines
      if not visible and vim.uv.hrtime() > stop then
        vim.defer_fn(step, 1)
        return
      end
    end
  end
  step()
end

return M
