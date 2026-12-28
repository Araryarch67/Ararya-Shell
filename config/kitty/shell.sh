# Ararya Shell in the terminal, for Bash and Zsh: the ghost with facts about the computer, and the prompt (~/.config/starship.toml).
# One line in ~/.bashrc or ~/.zshrc brings it. Without that line everything is as it was.
case $- in *i*) ;; *) return 0;; esac
case ${TERM:-dumb} in linux|dumb) return 0;; esac      # a console has no letters for it

# greets every new window of kitty, but not a shell inside a shell
if [ "$TERM" = xterm-kitty ] && [ "${KITTY_GREETED:-}" != "${KITTY_PID:-}:${KITTY_WINDOW_ID:-}" ] && command -v fastfetch >/dev/null; then
    export KITTY_GREETED="${KITTY_PID:-}:${KITTY_WINDOW_ID:-}"
    # the ghost sits on top in a narrow window
    if [ "$(tput cols 2>/dev/null || echo 82)" -ge 82 ]; then fastfetch; else fastfetch --logo-position top; fi
fi

if command -v starship >/dev/null; then
    if [ -n "${ZSH_VERSION:-}" ]; then eval "$(starship init zsh)"; elif [ -n "${BASH_VERSION:-}" ]; then eval "$(starship init bash)"; fi
fi
