if [[ -x /opt/homebrew/bin/brew && -z "$HOMEBREW_PREFIX" ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

typeset -U path
path=("$HOME/.local/bin" $path)

export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""
plugins=(git)

HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000

source "$ZSH/oh-my-zsh.sh"

CATPPUCCIN_FLAVOR=mocha
source "$HOME/.dotfiles/catppuccin-zsh/catppuccin.zsh-theme"

export CLICOLOR=1
alias ls='ls -G'
alias grep='grep --color=auto'
alias v='nvim'

if (( ${+commands[mise]} )); then
  eval "$(mise activate zsh)"
fi

if [[ -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
  source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi

if [[ -r "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
  source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
