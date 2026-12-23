#!/bin/sh
# Tells the Neovim that hosts this Claude Code session about its state: needs | done | working.
# Neovim finds the terminal from this script's pid; see nvim/.config/nvim/lua/util/claude_status.lua.
[ -S "$NVIM" ] || exit 0 # Claude runs outside Neovim, or that Neovim is gone

exec nvim --server "$NVIM" --remote-expr "v:lua.require'util.claude_status'.on_event('$1', $$)" >/dev/null
