-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
--
vim.opt.clipboard = "unnamedplus"

vim.opt.winbar = "%=%m %f"

vim.opt.wrap = true

-- Show "nvim: <project>" as the window title so it is easy to find in Alt+Tab,
-- with a bell in front while a Claude terminal waits for input
vim.opt.title = true
vim.opt.titlestring = "%{v:lua.require'util.claude_status'.title_prefix()}nvim: %{fnamemodify(getcwd(), ':t')}"

-- Claude Code in Neovim terminals: always its fullscreen renderer, repainted in full every frame. Opening a
-- picker or a split can resize a terminal and undo it before Claude is told, which shifts the screen by a row;
-- a renderer that only sends changes then types on the wrong line. How to scroll it: see README.md.
vim.env.CLAUDE_CODE_NO_FLICKER = "1"
vim.env.CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT = "1"
-- Lets <C-o> open its chat as a buffer here instead of in a nested nvim (lua/util/claude_transcript.lua)
vim.env.VISUAL = vim.fn.stdpath("config") .. "/bin/claude-editor"

-- Keep the markdown-preview browser tab open when switching to another buffer
vim.g.mkdp_auto_close = 0

-- Home is on ecryptfs (143-byte filename limit), too short for full-path swap names of
-- deep project files (E303); the runtime dir is a private tmpfs with the usual 255 limit
if vim.env.XDG_RUNTIME_DIR then
  vim.opt.directory = vim.env.XDG_RUNTIME_DIR .. "/nvim/swap//"
end
