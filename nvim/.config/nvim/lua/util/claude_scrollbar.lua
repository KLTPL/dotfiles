-- Scrollbar at the right edge of the chat buffer (util/claude_transcript.lua): where the screen is in the whole chat.
local M = {}

-- Smaller ones are hard to see in a long chat
local MIN_HEIGHT = 2

--- Row and height of the bar in the window `win`, nil if the whole chat fits
local function geometry(win)
  local height = vim.api.nvim_win_get_height(win) - vim.fn.getwininfo(win)[1].winbar
  local first, last = vim.fn.line("w0", win), vim.fn.line("w$", win)
  local total = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
  local hidden = total - (last - first + 1)
  if hidden <= 0 or height <= MIN_HEIGHT then
    return nil
  end
  local size = math.max(MIN_HEIGHT, math.floor(height * (total - hidden) / total + 0.5))
  return math.floor((height - size) * (first - 1) / hidden + 0.5), size
end

--- Shows the bar in every window with the chat `buf`, for as long as it is there
function M.attach(buf)
  local bars = {} -- window -> its bar, also a window
  local empty = vim.api.nvim_create_buf(false, true)

  local function update()
    for win, bar in pairs(bars) do
      if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_buf(win) ~= buf or not geometry(win) then
        pcall(vim.api.nvim_win_close, bar, true) -- can be gone along with its window
        bars[win] = nil
      end
    end
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      local row, height = geometry(win)
      if row then
        local config = {
          relative = "win",
          win = win,
          row = row,
          col = vim.api.nvim_win_get_width(win) - 1,
          width = 1,
          height = height,
          focusable = false,
          style = "minimal",
        }
        if bars[win] and vim.api.nvim_win_is_valid(bars[win]) then
          vim.api.nvim_win_set_config(bars[win], config)
        else
          config.noautocmd = true
          bars[win] = vim.api.nvim_open_win(empty, false, config)
          vim.wo[bars[win]].winhighlight = "NormalFloat:PmenuThumb"
        end
      end
    end
  end

  -- TextChanged: older messages were added
  vim.api.nvim_create_autocmd({ "WinScrolled", "TextChanged", "BufWinEnter" }, { buffer = buf, callback = update })
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    callback = function()
      for _, bar in pairs(bars) do
        pcall(vim.api.nvim_win_close, bar, true)
      end
      vim.api.nvim_buf_delete(empty, { force = true })
    end,
  })
  update()
end

return M
