#!/usr/bin/env python3
"""Put the shots of tools/screens.sh on one labelled sheet per group. Usage: screen_sheets.py <shots dir> <out dir>"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SHOTS, OUT = Path(sys.argv[1]), Path(sys.argv[2])
GROUPS = {"1-route": ("route",), "2-climbs": ("climb",), "3-surface-rain": ("surface", "rain"), "4-heart": ("heart",),
          "5-daylight": ("daylight",)}
W, H, PAD, CAP = 480, 800, 24, 40

names = [line.split()[0] for line in (Path(__file__).parent / "screens.txt").read_text().splitlines() if line.strip()]
for sheet, starts in GROUPS.items():
    group = [n for n in names if n.startswith(starts)]
    cols = min(4, len(group))
    rows = (len(group) + cols - 1) // cols
    im = Image.new("RGB", (cols * (W + PAD) + PAD, rows * (H + CAP + PAD) + PAD), (64, 64, 64))
    draw = ImageDraw.Draw(im)
    for i, name in enumerate(group):
        x, y = PAD + i % cols * (W + PAD), PAD + i // cols * (H + CAP + PAD)
        draw.text((x, y), name, fill="white", font_size=28)
        im.paste(Image.open(SHOTS / f"{name}.png").convert("RGB"), (x, y + CAP))
    im.save(OUT / f"{sheet}.png", optimize=True)
    print(sheet, len(group))
