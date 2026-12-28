# The greeting and the prompt of the terminal: fastfetch and Starship. install.sh sources this. A prompt of your own stays, and so does a starship.toml of your own.
prompt_own() {      # does this file have a prompt that did not come with the system?
    [ -e "$1" ] || return 1
    local skel="${ARARYA_SKEL:-/etc/skel}/${1##*/}"
    { if [ -e "$skel" ]; then grep -vxFf "$skel" "$1"; else cat "$1"; fi || true; } | grep -v '^[[:space:]]*#' | grep -vxF "PS1='[\\u@\\h \\W]\\\$ '" | grep -qiE 'starship|fastfetch|neofetch|(^|[^A-Z_])(PS1|PROMPT|PROMPT_COMMAND)=|oh-my|powerlevel|powerline|spaceship|liquidprompt|prompt +(pure|adam)'
}
prompt_in() {       # FILE SHELL
    if grep -qs kitty/shell "$1" || prompt_own "$1"; then return 0; fi
    mkdir -p "$(dirname "$1")"; printf '\n# Ararya Shell: the greeting and the prompt of the terminal. Delete this line to get the old ones back\n' >> "$1"
    case $2 in
        fish) echo 'test ! -f ~/.config/kitty/shell.fish; or source ~/.config/kitty/shell.fish' >> "$1";;
        *) echo '[ ! -f ~/.config/kitty/shell.sh ] || . ~/.config/kitty/shell.sh' >> "$1";;
    esac
}
prompt() {
    local toml="$conf/starship.toml"
    if [ ! -e "$toml" ] || [ -n "${before[$toml]:-}" ]; then put "$here/config/starship/starship.toml" "$toml"; fi
    # only once: who deletes the line does not want it back
    local done_="${XDG_STATE_HOME:-$HOME/.local/state}/ararya/prompt"
    [ ! -e "$done_" ] || return 0
    prompt_in "$HOME/.bashrc" bash
    # a login shell reads this one, and Bash without a system behind it does not go on to .bashrc
    [ -e "$HOME/.bash_profile" ] || [ -e "$HOME/.profile" ] || printf '[ ! -f ~/.bashrc ] || . ~/.bashrc\n' > "$HOME/.bash_profile"
    case "${SHELL:-}" in *zsh) prompt_in "${ZDOTDIR:-$HOME}/.zshrc" zsh;; *fish) prompt_in "$conf/fish/config.fish" fish;; esac
    mkdir -p "$(dirname "$done_")"; : > "$done_"
}
