#!/usr/bin/env python3
"""Print the vertical ink runs (top..bottom) and the gaps between them of screenshots. Usage: ink_rows.py shot.png..."""
import sys
from PIL import Image

for p in sys.argv[1:]:
    im = Image.open(p).convert("L")
    w, h = im.size
    rows = [y for y in range(h) if max(im.crop((24, y, 456, y + 1)).getdata()) > 60]
    runs = []
    for y in rows:
        if runs and y == runs[-1][1] + 1:
            runs[-1][1] = y
        else:
            runs.append([y, y])
    print(p)
    for i, (a, b) in enumerate(runs):
        print("  %3d..%3d  gap after: %s" % (a, b, runs[i + 1][0] - b - 1 if i + 1 < len(runs) else "-"))
