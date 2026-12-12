# ~/.zshrc — minimal fallback shell config
# The interactive shell is fish (see ~/.config/fish/config.fish).
autoload -Uz colors && colors

PROMPT='%F{183}%n@%m%f:%F{110}%~%f$ '
alias ls='ls --color=auto'
alias ll='ls -lah'
alias grep='grep --color=auto'

if command -v fastfetch >/dev/null 2>&1; then
    fastfetch
fi
