-- Lays out Markdown the way Claude Code shows it: markup removed, text wrapped, tables as boxes.
-- Only the text; util/claude_colors.lua adds the colors afterwards.
local M = {}

-- Before the first row of a result, with the no-break space Claude puts there
M.RESULT = "  ⎿ \u{00a0}"

local cells = vim.api.nvim_strwidth

--- "1 file", "2 files"
function M.count(n, one, many)
  return n .. " " .. (n == 1 and one or many or one .. "s")
end

--- `text` in lines of at most `width` cells, broken at spaces
function M.wrap(text, width)
  local lines, line = {}, nil
  for space, word in text:gmatch("(%s*)(%S+)") do
    if line and cells(line .. space .. word) > width then
      lines[#lines + 1], line = line, word
    else
      line = (line or "") .. space .. word
    end
  end
  lines[#lines + 1] = line or ""
  return lines
end

-- Markup outside of inline code -> what is left of it
local MARKUP = {
  { "%[([^%]]+)%]%((.-)%)", "%1 (%2)" }, -- link
  { "%*%*", "" },
  { "%*(%w[^*]*)%*", "%1" },
  { "%f[%w_]_(%w[^_]*)_%f[^%w_]", "%1" }, -- not in snake_case
  { "\\(%p)", "%1" },
}

local function strip_markup(text)
  local parts = vim.split(text, "`+")
  for n = 1, #parts, 2 do -- the parts in between are inline code
    for _, markup in ipairs(MARKUP) do
      parts[n] = parts[n]:gsub(markup[1], markup[2])
    end
  end
  return table.concat(parts)
end

local function table_row(line)
  local row = {}
  local inner = line:gsub("\\|", "\1"):match("^%s*|(.*)|%s*$")
  for _, cell in ipairs(vim.split(inner, "|", { plain = true })) do
    row[#row + 1] = vim.trim(strip_markup((cell:gsub("\1", "|"))))
  end
  return row
end

local function draw_table(rows, width)
  local columns = #rows[1]
  local widths, total = {}, 3 * columns + 1
  for c = 1, columns do
    widths[c] = 1
    for _, row in ipairs(rows) do
      widths[c] = math.max(widths[c], cells(row[c] or ""))
    end
    total = total + widths[c]
  end
  while total > width and math.max(unpack(widths)) > 5 do
    local widest = 1
    for c = 2, columns do
      widest = widths[c] > widths[widest] and c or widest
    end
    widths[widest], total = widths[widest] - 1, total - 1
  end

  local function border(left, middle, right)
    local bars = vim.tbl_map(function(w)
      return ("─"):rep(w + 2)
    end, widths)
    return left .. table.concat(bars, middle) .. right
  end

  local lines = { border("┌", "┬", "┐") }
  for r, row in ipairs(rows) do
    local wrapped, height = {}, 1
    for c = 1, columns do
      wrapped[c] = M.wrap(row[c] or "", widths[c])
      height = math.max(height, #wrapped[c])
    end
    for i = 1, height do
      local parts = {}
      for c = 1, columns do
        local text = wrapped[c][i - math.floor((height - #wrapped[c]) / 2)] or "" -- centered vertically
        local free = math.max(widths[c] - cells(text), 0)
        local left = r == 1 and math.floor(free / 2) or 0
        parts[c] = (" "):rep(left) .. text .. (" "):rep(free - left)
      end
      lines[#lines + 1] = "│ " .. table.concat(parts, " │ ") .. " │"
    end
    lines[#lines + 1] = r < #rows and border("├", "┼", "┤") or border("└", "┴", "┘")
  end
  return lines
end

--- Lines of the Markdown `text`, at most `width` cells wide except for code
function M.markdown(text, width)
  local source, out = vim.split(vim.trim(text), "\n"), {}
  local in_code, i = false, 1
  while i <= #source do
    local line = source[i]
    if line:find("^%s*```") then
      in_code = not in_code
    elseif in_code then
      out[#out + 1] = line
    elseif line:find("^%s*|.*|%s*$") then
      local rows = {}
      while source[i] and source[i]:find("^%s*|.*|%s*$") do
        if not source[i]:find("^[%s|:-]+$") then
          rows[#rows + 1] = table_row(source[i])
        end
        i = i + 1
      end
      vim.list_extend(out, #rows > 0 and draw_table(rows, width - 3) or {}) -- Claude leaves these columns free
      i = i - 1
    else
      line = line:gsub("^#+%s+", "")
      local prefix = line:match("^%s*[-*+]%s+") or line:match("^%s*%d+[.)]%s+") or line:match("^%s*>%s?") or ""
      local first = prefix:gsub("[*+]", "-"):gsub(">", "▎")
      local rest = first:find("▎") and first or (" "):rep(#prefix)
      for n, part in ipairs(M.wrap(strip_markup(line:sub(#prefix + 1)), width - cells(first))) do
        out[#out + 1] = (n == 1 and first or rest) .. part
      end
    end
    i = i + 1
  end
  return out
end

return M
