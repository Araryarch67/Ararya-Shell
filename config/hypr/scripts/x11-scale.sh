#!/bin/sh
# Tell X11 apps (Steam and others) how big to draw, from the scale of the screen in use.
# Needed because xwayland.force_zero_scaling makes them draw at the real resolution.
for i in 1 2 3 4 5 6 7 8 9 10; do
    scale=$(hyprctl monitors 2>/dev/null | awk '/scale:/ { s = $2 } /focused: yes/ { f = s } END { print f ? f : s }')
    [ -n "$scale" ] && break
    sleep 0.3
done
[ -n "$scale" ] || exit 1
# games and Steam open on the screen X11 calls the first one: the one in use, or the laptop screen
if command -v xrandr >/dev/null; then
    main=$(hyprctl monitors | awk '/^Monitor/ { m = $2 } /focused: yes/ { print m }')
    [ -z "$main" ] || xrandr 2>/dev/null | grep -q "^$main connected primary" || xrandr --output "$main" --primary 2>/dev/null
fi
dpi=$(awk -v s="$scale" 'BEGIN { printf "%d", s * 96 + 0.5 }')
xprop -root -notype RESOURCE_MANAGER 2>/dev/null | grep -q "Xft\.dpi:\\\\t$dpi\\(\\\\n\|\"\)" && exit 0     # already right
# keep any other X resources
rest=$(xprop -root -notype RESOURCE_MANAGER 2>/dev/null | sed -n 's/^RESOURCE_MANAGER = "\(.*\)"$/\1/p')
rest=$(printf '%b' "$rest" | grep -v '^Xft\.dpi:')
xprop -root -f RESOURCE_MANAGER 8s -set RESOURCE_MANAGER "$(printf 'Xft.dpi:\t%s\n%s' "$dpi" "$rest")"
