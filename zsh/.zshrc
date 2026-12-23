# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"
ZSH_DISABLE_COMPFIX="true"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="powerlevel10k/powerlevel10k"
#ZSH_THEME="crunch"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(git zsh-syntax-highlighting zsh-autosuggestions)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
if [[ -n $SSH_CONNECTION ]]; then
  export EDITOR='vim'
else
  export EDITOR='nvim'
fi

# Compilation flags
# export ARCHFLAGS="-arch $(uname -m)"

# Set personal aliases, overriding those provided by Oh My Zsh libs,
# plugins, and themes. Aliases can be placed here, though Oh My Zsh
# users are encouraged to define aliases within a top-level file in
# the $ZSH_CUSTOM folder, with .zsh extension. Examples:
# - $ZSH_CUSTOM/aliases.zsh
# - $ZSH_CUSTOM/macos.zsh
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"
alias studiaf='cd /home/kltpl/Desktop/folder/studia/Semestr\ 3/'
alias studia='cd /home/kltpl/Documents/studia/'
alias laby='cd /home/kltpl/Documents/studia/laby-sem3/'
alias labyb='cd /home/kltpl/Documents/studia/laby-sem3/Bazy-danych/'
alias labys='cd /home/kltpl/Documents/studia/laby-sem3/Systemy-operacyjne'
alias labyt='cd /home/kltpl/Documents/studia/laby-sem3/Technologia-programowania/'
alias lektorat='cd ~/Desktop/folder/studia/Semestr\ 3/Lektorat\ A2\ Niemiecki/'
alias dlubanie='cd ~/Desktop/folder/dlubanie-w-kodzie/'
alias local-music='cd ~/Desktop/folder/rzeczy/local-music/'
alias rzeczy='cd ~/Desktop/folder/rzeczy/'
alias folder='cd ~/Desktop/folder/'
alias cw='cd ~/Desktop/folder/claude/'
alias zajf='cd ~/Documents/projects/zajecia-f/'
alias zajt='cd ~/Documents/projects/zajecia-t/'
alias solvro='cd ~/Documents/solvro/'
alias dotfiles='cd ~/dotfiles/'
alias prod='cd ~/Documents/projects'

# Open nvim with a terminal buffer: tnvim here, tnv in its own window (see nv below)
alias tnvim='nvim -c startinsert -c terminal'
alias tnv='nv -c startinsert -c terminal'

# Open nvim with Claude Code in a terminal buffer: cnvim here, cnv in its own window (see nv below).
# Arguments go to claude (e.g. cnvim -w feat-x, cnv -r), and nvim follows Claude into a worktree
# (see nvim/.config/nvim/lua/util/claude_term.lua).
_claude_worktrees_dir() {
  print -r -- ${$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null):h}/.claude/worktrees
}
_claude_nvim() {
  local launcher=$1
  shift
  local -a args=("$@")
  local i=${args[(i)-w]}
  (( i > $#args )) && i=${args[(i)--worktree]}
  # A bare -w gets the next free new-worktree-N name instead of Claude's random one
  if (( i <= $#args )) && [[ -z ${args[i+1]} || ${args[i+1]} == -* ]]; then
    local dir=$(_claude_worktrees_dir) n=1
    while [[ -e $dir/new-worktree-$n ]]; do (( n++ )); done
    args[i+1,i]=(new-worktree-$n)
  fi
  CLAUDE_TERM_ARGS="${(pj:\n:)args}" $launcher -c startinsert -c 'lua require("util.claude_term").open()'
}
cnvim() { _claude_nvim nvim "$@" }
cnv() { _claude_nvim nv "$@" }

# Tab completion for cnvim and cnv: -w completes this repo's Claude worktrees, each shown with its
# current branch, since the folder keeps its first name when Claude renames the branch
_claude_worktree_names() {
  local dir=$(_claude_worktrees_dir) wt line
  local -a items
  for line in ${(f)"$(git worktree list --porcelain 2>/dev/null)"}; do
    case $line in
      worktree\ *) wt=${line#worktree } ;;
      branch\ *) [[ $wt == $dir/* ]] && items+=("${wt:t}:${line#branch refs/heads/}") ;;
      detached) [[ $wt == $dir/* ]] && items+=("${wt:t}:(detached HEAD)") ;;
    esac
  done
  _describe 'worktree' items
}
_cnvim() {
  _arguments \
    '(-w --worktree)'{-w,--worktree}'[run in a git worktree]::worktree name:_claude_worktree_names' \
    '(-r --resume -c --continue)'{-r,--resume}'[resume a session (picker without a name)]::session name: ' \
    '(-r --resume -c --continue)'{-c,--continue}'[continue the most recent session]'
}
compdef _cnvim cnvim cnv

alias ip='ip -color'
alias grep='grep --color=auto'

# Open nvim in its own maximized window (see nvim/.local/bin/nvim-ide).
# The calling terminal is hidden (minimized and removed from the panel and Alt+Tab) meanwhile
# and restored once nvim exits (needs xdotool and wmctrl).
nv() {
  local win=$(xdotool getactivewindow)
  wmctrl -i -r "$win" -b add,skip_taskbar,skip_pager
  xdotool windowminimize "$win"
  {
    nvim-ide "$@"
  } always {
    wmctrl -i -r "$win" -b remove,skip_taskbar,skip_pager
    wmctrl -i -a "$win"
  }
}

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh


# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# To customize prompt, run `p10k configure` or edit ~/dotfiles/.p10k.zsh.
[[ ! -f ~/dotfiles/.p10k.zsh ]] || source ~/dotfiles/.p10k.zsh

# Mark each prompt with OSC 133 so Neovim's [[ / ]] can jump between prompts in :terminal.
# The empty line between prompts (POWERLEVEL9K_PROMPT_ADD_NEWLINE is off) goes before the mark.
autoload -Uz add-zsh-hook
_osc133_prompt_mark() {
  (( ${+_osc133_not_first} )) && print
  typeset -g _osc133_not_first=1
  print -Pn '\e]133;A\e\\'
}
add-zsh-hook precmd _osc133_prompt_mark

# pnpm
export PNPM_HOME="/home/kltpl/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# Machine-local secrets (API keys, e.g. UNSPLASH_ACCESS_KEY); not tracked in dotfiles.
[[ ! -f ~/.secrets.zsh ]] || source ~/.secrets.zsh

# zoxide: `z <part of name>` jumps to a visited directory, `zi` picks one with fzf. Keep at the end.
(( ! $+commands[zoxide] )) || eval "$(zoxide init zsh)"
