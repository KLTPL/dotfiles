# 💤 My LazyVim config

## 🧩 Plugins

### 🎓 Learning LazyVim and good practices

#### ⬩ [hardtime.nvim](https://github.com/m4xshen/hardtime.nvim)

Blocks you from using the mouse and ineffective keymaps.

#### ⬩ [precognition.nvim](https://github.com/tris203/precognition.nvim)

Displays tips under the selected line on how to move to a particular place.

Currently disabled (`enabled = false` in `lua/plugins/precognition.lua`).

### 📈 Workflow and productivity

#### ⬩ [scope.nvim](https://github.com/tiagovla/scope.nvim)

Makes tabpages separated, so they don't share the same buffers, making them effectively a workspace tool.

Use with the [lualine.nvim](#lualine-nvim) plugin to see tabpages' numbers clearly (by default scope makes the tabs disappear when there's only one buffer opened in a tabpage).

#### ⬩ [neo-tree.nvim](https://github.com/nvim-neo-tree/neo-tree.nvim)

File explorer, enabled through the LazyVim extra. Dotfiles are shown by default.

### 🖥️ UI

<a id="lualine-nvim"></a>

#### ⬩ [lualine.nvim](https://github.com/nvim-lualine/lualine.nvim)

I use it to move tabpage labels (numbers you see on the top right buffer powerd by the bufferline.nvim plugin) to the bottom right bar.

#### ⬩ [bufferline.nvim](https://github.com/akinsho/bufferline.nvim)

Terminal buffers show a custom label instead of `<pid>:/usr/bin/zsh`. Run `:Tn <label>` (or `:TermName <label>`, Tab-completes known labels) in a terminal to set it (defaults to `term <bufnr>`). Running `claude` in an unlabelled terminal labels it automatically as `claude 1`, `claude 2`, ...; hand-set labels are never overridden and get a number only when taken. Labels listed in `lua/config/term_icons.lua` (`claude`, `interactive`, `exec`, `logs`) get their own icon, numbered ones included; `<leader>Tc` opens Claude Code in a new labelled terminal. The commands and auto-labelling live in `lua/util/term_name.lua`, the display logic in `lua/plugins/bufferline.lua`.

When a Claude Code terminal I'm not looking at needs input, its tab icon becomes a bell, the window title gets a 🔔 (visible in Alt+Tab) and a desktop alert pops up. When Claude finishes, only the icon changes, to a check. Marks clear once the terminal is in view. Claude's hooks (`claude/.claude/settings.json`) report the state through `claude/.claude/hooks/nvim-status.sh`, and `lua/util/claude_status.lua` does the rest. Needs Linux (`/proc`) and `notify-send`.

Claude Code always uses its fullscreen renderer inside Neovim (set in `lua/config/options.lua`), so its output is not in the terminal buffer. `<C-o>` in terminal mode opens the chat as a buffer at the same place, with tool output collapsed (`lua/util/claude_transcript.lua`): all vim motions work, the text is colored like in Claude (`lua/util/claude_colors.lua`, code with the colorscheme's syntax colors), `{`/`}` go to the previous/next prompt (`}` on the latest one: the end of the chat), `gy` yanks without Claude's indent and line breaks, and `q` returns to the prompt. A scrollbar shows where the screen is in the whole chat (`lua/util/claude_scrollbar.lua`). `<C-o>` again shows Claude's own view with full tool output, where `v` opens the buffer and `q` returns. Claude leaves messages from before a compaction out of the exported chat; `lua/util/claude_history.lua` adds them back from the session's `.jsonl` file. That file can have hundreds of MB, so a second Neovim reads it in the background (`lua/util/claude_older.lua`): the buffer opens with the recent messages, and the older ones appear above them a moment later.

#### ⬩ [render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim)

Renders markdown in the buffer, enabled through the LazyVim `lang.markdown` extra. Rendering is off by default; toggle it with `<leader>um`.

### 🛠️ Tools

#### ⬩ [kulala.nvim](https://github.com/mistweaverco/kulala.nvim)

Lets you fetch APIs from a simple .http file.
