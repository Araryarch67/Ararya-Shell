#!/bin/sh
# Builds spectrum.c when it is new or has changed, then runs it.
src="$(dirname "$0")/spectrum.c"
dir="${XDG_CACHE_HOME:-$HOME/.cache}/ararya-shell"
bin="$dir/spectrum-$(cksum < "$src" | cut -d' ' -f1)"
if [ ! -x "$bin" ]; then
    mkdir -p "$dir" && rm -f "$dir"/spectrum-*
    cc -O2 -ffast-math -o "$bin.$$" "$src" -lm && mv "$bin.$$" "$bin" || exit 127
fi
exec "$bin" "$@"
