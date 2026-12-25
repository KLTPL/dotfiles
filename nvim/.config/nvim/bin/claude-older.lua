-- Run by lua/util/claude_older.lua in a second Neovim: a long session has hundreds of MB, and reading them would
-- block the first one. Gets { path, lines, width, stop } on stdin and prints the result as mpack.
local input = vim.mpack.decode(io.read("*a"))
local rows = require("util.claude_session").rows(input.path, '"uuid":"')
local older, at = require("util.claude_history").missing(input.lines, rows, input.width)
local messages = require("util.claude_markdown").messages(rows, input.stop)
io.write(vim.mpack.encode({ older = older, at = at, messages = messages }))
