# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your Oh My Zsh installation.
# No NixOS o oh-my-zsh e os plugins vêm do sistema (nixos/configuration.nix
# exporta ZSH e ZSH_CUSTOM); nos outros, ficam em ~/.oh-my-zsh
export ZSH="${ZSH:-$HOME/.oh-my-zsh}"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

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
ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH/custom}"

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(
	git
	zsh-autosuggestions
  	zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh

# Configuração do Starship

eval "$(starship init zsh)"

# Máquina de casa ou do trabalho: `ambiente` mostra, `ambiente home|work` troca.
# Use $AMBIENTE em configs que mudam entre as duas.
export AMBIENTE="$(cat "$HOME/.config/ambiente/atual" 2>/dev/null || echo home)"
ambiente() { "$HOME/.config/ambiente/ambiente" "$@" && export AMBIENTE="$(cat "$HOME/.config/ambiente/atual" 2>/dev/null || echo home)" }
compdef '_values ambiente home work' ambiente

# Troca o tema de todos os programas: `tema` abre a lista, `tema <nome>` troca direto
tema() { "$HOME/.config/temas/tema" "$@" }
_tema() { compadd -- "$HOME"/.config/temas/paletas/*.sh(N:t:r) }
compdef _tema tema

# Gera os arquivos de cores se faltarem ou se um pull trouxer modelos/paletas novos
() {
  local gerado="$HOME/.config/zsh/tema.zsh"
  local -a novos=("$HOME"/.config/temas/{modelos,paletas}/*(N))
  local f
  for f in $novos; do
    if [[ ! -e "$gerado" || "$f" -nt "$gerado" ]]; then
      tema -a
      return
    fi
  done
}

# Cores do fzf e das sugestões; relidas a cada prompt para seguir a troca de tema
_carregar_tema() { [[ -r "$HOME/.config/zsh/tema.zsh" ]] && source "$HOME/.config/zsh/tema.zsh" }
autoload -Uz add-zsh-hook
add-zsh-hook precmd _carregar_tema

# Configuração do  z

eval "$(zoxide init --cmd cd zsh)"
# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='nvim'
# fi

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

# Vim mode no Zsh
bindkey -v

# Velocidade para reconhecer ESC
export KEYTIMEOUT=1

# h j k l no modo normal
bindkey -M vicmd 'h' backward-char
bindkey -M vicmd 'j' down-line-or-history
bindkey -M vicmd 'k' up-line-or-history
bindkey -M vicmd 'l' forward-char

alias dcdup="docker compsose down -v && docker compose up"

alias gits="git status"

alias gitc="git commit"

alias epy="~/.venvs/epy/bin/epy"

alias kubectl="minikube kubectl --"

alias tmux-nes-att='env -u TMUX tmux -L nested attach -t'

alias nv='nvim'

alias rmrf="rm -rf -i"

echocp() {
  echo -n "$1" | xclip -sel clip
}

grepTest() {
   grep -r "$1" ./
}

mkcd() {
    mkdir -p "$1" && cd "$1"
}

#THIS MUST BE AT THE END OF THE FILE FOR SDKMAN TO WORK!!!
export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion
export PATH="$PATH:/opt/nvim"


# Added by Antigravity CLI installer
export PATH="/home/vyctor/.local/bin:$PATH"


# Load Angular CLI autocompletion.
# source <(ng completion script)
