set -gx GOPATH $HOME/go
set -gx GOBIN $GOPATH/bin
set -gx GOROOT /usr/local/go

fish_add_path --path --move /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin $HOME/bin /usr/local/bin
fish_add_path --path --append $GOBIN $GOROOT/bin /opt/nvim-linux64/bin \
    $HOME/zig $HOME/zls/zig-out/bin $HOME/ols $HOME/c3c/build $HOME/c3-lsp/server/bin \
    $HOME/.o3-cli/bin $HOME/.local/bin

set -gx EDITOR nvim
if test -n "$SSH_CONNECTION"
    set -gx EDITOR vim
end

status is-interactive; or return

set -g fish_greeting
set -g fish_color_valid_path normal
set -g fish_pager_color_prefix --bold

alias gs 'git status'
alias nn 'nvim'
alias e exit

if type -q thefuck
    TF_SHELL=fish thefuck --alias | source
end

function fish_title
    path basename "$PWD"
end

function fish_prompt
    set_color 585858
    echo -n (prompt_pwd --dir-length=0)
    set_color 87af87
    fish_git_prompt ' [%s]'
    set_color d787af
    echo -n ' ❯ '
    set_color normal
end
