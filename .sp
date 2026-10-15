## version of lubuntu
# lsb_release -a
## kernel version
# uname -srm
## update
# sudo do-release-upgrade

set -o vi
bind -m vi-insert  '"\C-l": clear-screen'
bind -m vi-command '"\C-l": clear-screen'
export EDITOR=nvim
export VISUAL=nvim
# sudo update-alternatives --set editor /usr/bin/vim.basic

alias esp='nvim ~/.sp'
alias ssp='source ~/.sp'

alias ekp='nvim ~/.kp'
alias skp='source ~/.kp'

alias evp='nvim ~/.vimrc'
alias enp='nvim ~/dotfiles/nvim/init.lua'

alias etp='nvim ~/.tmux.conf'
alias stp='tmux source ~/.tmux.conf'

alias v='nvim'
alias u='cd ..'
alias uu='cd ../..'
alias uuu='cd ../../..'
alias b='cd -'

alias rgp='rg -P'
alias fgp='find . -type f | rg -P'

alias f2c='xclip -selection c <'

alias tls='tmux ls'
alias tns='tmux new -s'
alias tat='tmux attach -t'

# fzf
# NB: aliases (e.g. rgp) don't expand in fzf's non-interactive `sh -c`, so use the real binary.
export FZF_DEFAULT_COMMAND='rg --files'

# git
alias gu='git checkout'
alias gup='git checkout HEAD~1'
alias gun='git checkout `git rev-list HEAD..main | tail -1`'
alias gum='git checkout main'
alias gfm='git fetch . HEAD:main'
alias gs='git status'
alias gb='git branch'
alias gbd='git branch -d'
alias gd='git diff'
alias gdp='git diff HEAD~ HEAD'
alias gsh='git show'
alias gsf='git show --name-only'
alias gc='git commit'
alias gca='git commit -a --amend --no-edit'
alias gm='git merge --ff-only'
alias glg="git log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --branches"
alias gimme='gfm && gum && gb -d'
# git log --oneline --graph -n11
# gh repo create tjs0/... --private --source=. --remote=origin --push
## delete local copy of origin/HEAD
# git remote set-head origin -d

# usage: git-reparent <commit> <newbase> [<tip>]
# > git-reparent branch1 branch2 branch1-parent
git-reparent() {
    if [ $# -lt 2 ]; then
        echo "usage: git-reparent <commit> <newbase> [<tip>]" >&2
        return 1
    fi
    local commit="$1" newbase="$2" tip="$3"

    if [ -z "$tip" ]; then
        local branches count
        branches=$(git branch --contains "$commit" --format='%(refname:short)')
        count=$(printf '%s\n' "$branches" | grep -c .)
        if [ "$count" -ne 1 ]; then
            echo "expected exactly one branch containing $commit, found $count:" >&2
            printf '%s\n' "$branches" >&2
            return 1
        fi
        tip="$branches"
    fi

    git rebase --onto "$newbase" "$commit^" "$tip"
}

# claude
alias ecp='nvim ~/.claude/settings.json'
alias clp='claude plugin'
alias clu='claude update'
alias cq='claude --model sonnet --effort low'

# agy
alias agyso='agy --model=claude-sonnet-5-5-medium'

# codex
# In Herdr: --no-daemon, because the shared app-server daemon runs every
# session's hooks with the env of the pane that started it, so Herdr hooks
# report to that pane. Report "ctx ?%" first: Codex fires no hook until the
# first prompt, and the pane may hold a previous session's token.
codex() {
    if [ "${HERDR_ENV:-}" = "1" ] && [ -n "${HERDR_PANE_ID:-}" ] && [ -n "${HERDR_BIN_PATH:-}" ]; then
        "$HERDR_BIN_PATH" pane report-metadata "$HERDR_PANE_ID" \
            --source custom:codex-metrics --token "ctx=ctx ?%" \
            --seq "$(date +%s%N)" >/dev/null 2>&1
        command codex --no-daemon "$@"
    else
        command codex "$@"
    fi
}

# archives
# unzip foo.zip
# untargz foo.tar.gz
alias untargz='tar -xvzf'

# symlink
# ln -s /full/path/target link

# fix appimage issue
# https://www.randomds.com/2025/08/25/fixing-appimage-sandbox-errors-on-ubuntu-a-complete-system-wide-solution/

# open file
alias of=xdg-open
