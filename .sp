set -o vi
export EDITOR=vim
export VISUAL=vim
# sudo update-alternatives --set editor /usr/bin/vim.basic

alias esp='vim ~/.sp'
alias ssp='source ~/.sp'

alias evp='vim ~/.vimrc'

alias etp='vim ~/.tmux.conf'
alias stp='tmux source ~/.tmux.conf'

alias v='vim'
alias u='cd ..'
alias uu='cd ../..'
alias uuu='cd ../../..'
alias b='cd -'

alias gp='grep -P'
alias fgp='find . -type f | grep -P'
alias rgp='rg -uP'

alias tls='tmux ls'
alias tns='tmux new -s'
alias tat='tmux attach -t'

# fzf
export FZF_DEFAULT_COMMAND='rgp --files'

alias dop='docker compose --file docker-compose.yml pull'
alias dou='docker compose --file docker-compose.yml up -d'
# docker container prune
# docker system prune

## version of lubuntu
# lsb_release -a
## kernel version
# uname -srm
## update
# sudo do-release-upgrade

## --- rename nonsense
## zero pad rename
## 1 -> 01
# rename -n -d 's/^(\d) /sprintf("%02d ", $1)/e' */*
## --- 1.mp3 -> 01.mp3
# --- rename -d 's/^(\d)/sprintf("%02d", $1)/e' *
## 1a -> 01a
# rename -n -d 's/^(\d)([abc]) /sprintf("%02d$2 ", $1)/e' */*
## 1. -> 01.
# rename -n -d 's/^(\d)\./sprintf("%02d.", $1)/e' */*
## 1-2 -> 01-02
# rename -n -d 's/^(\d+)-(\d+)/sprintf("%02d-%02d", $1, $2)/e' */*
## 1 to 2 -> 01-02
# rename -n -d 's/^(\d+) to (\d+)/sprintf("%02d-%02d", $1, $2)/e' */*

## flatten disc + unknown title
# rename -n 's|Disc (\d+)/(\d+) unknown title|Disc $1 $2|' */*

emf() {
  grep -oP "(?<=src=\")[^\"]+" $1 | sed "s/ /%20/g" > $2
}
smf() {
  sed "s/ /%20/g" $1 > $2
}

# grep -oP '(?<=container_name: ).*' docker-compose.yml | tr '\n' ' '
