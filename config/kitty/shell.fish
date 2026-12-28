# Ararya Shell in the terminal, for fish: the ghost with facts about the computer, and the prompt (~/.config/starship.toml)
if status is-interactive; and not contains -- "$TERM" linux dumb
    if test "$TERM" = xterm-kitty; and test "$KITTY_GREETED" != "$KITTY_PID:$KITTY_WINDOW_ID"; and type -q fastfetch
        set -gx KITTY_GREETED "$KITTY_PID:$KITTY_WINDOW_ID"; set -g fish_greeting
        if test $COLUMNS -ge 82; fastfetch; else; fastfetch --logo-position top; end
    end
    type -q starship; and starship init fish | source
end
