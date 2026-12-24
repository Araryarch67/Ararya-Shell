#!/usr/bin/env python3
"""Answers "x y" lines with the color of that pixel in a PPM picture (#rrggbb)."""
import mmap, re, sys
with open(sys.argv[1], "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m:
    h = re.match(rb"P6\s+(?:#.*\s+)*(\d+)\s+(\d+)\s+(\d+)\s", m[:200])
    w, start = int(h[1]), h.end()
    for l in sys.stdin:
        x, y = map(int, l.split())
        at = start + (y * w + x) * 3
        print("#" + m[at:at + 3].hex(), flush=True)
