# ~/.bashrc — minimal fallback shell config
# The interactive shell is fish (see ~/.config/fish/config.fish).
[[ $- != *i* ]] && return

PS1='\[\e[38;5;183m\]\u@\h\[\e[0m\]:\[\e[38;5;110m\]\w\[\e[0m\]\$ '
alias ls='ls --color=auto'
alias ll='ls -lah'
alias grep='grep --color=auto'

if command -v fastfetch >/dev/null 2>&1; then
    fastfetch
fi
