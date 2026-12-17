#!/usr/bin/env python3
"""Build doc images: colour swatches (from Gfx.mc / Zones.mc) and the README screen strips.

Run from the repo root: python3 tools/doc_images.py
"""
import re
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
IMG = ROOT / "docs" / "images"
SW = IMG / "swatches"

gfx = (ROOT / "app/devices/edge1050/source/common/Gfx.mc").read_text()
zones = (ROOT / "app/core/Zones.mc").read_text()


def const(name):
    return int(re.search(r"const %s = 0x([0-9a-fA-F]{6})" % name, gfx).group(1), 16)


def arr(src, name):
    m = re.search(r"const %s = \[([^\]]*)\]" % name, src)
    return [int(h, 16) for h in re.findall(r"0x([0-9a-fA-F]{6})", m.group(1))]


def rgb(c):
    return ((c >> 16) & 255, (c >> 8) & 255, c & 255)


def swatch(name, colour, hatch=None):
    w, h, s = 48, 20, 4  # drawn 4x, scaled down for smooth corners
    im = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w * s - 1, h * s - 1), radius=4 * s, fill=rgb(colour) + (255,))
    if hatch is not None:
        mask = Image.new("L", im.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * s - 1, h * s - 1), radius=4 * s, fill=255)
        lines = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lines)
        for x in range(-h * s, w * s, 6 * s):
            ld.line((x, h * s, x + h * s, 0), fill=rgb(hatch) + (255,), width=2 * s)
        im.paste(lines, (0, 0), Image.composite(lines, Image.new("RGBA", im.size), mask))
    # thin grey outline so black / white swatches show on both GitHub themes
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w * s - 1, h * s - 1), radius=4 * s, outline=(128, 128, 128, 255), width=s)
    im.resize((w, h), Image.LANCZOS).save(SW / f"{name}.png")


def strip(names, out, gap=48):
    shots = [Image.open(IMG / f"{n}.png").convert("RGBA") for n in names]
    w, h = shots[0].size
    assert all(s.size == (w, h) for s in shots), "screens must be the same size"
    im = Image.new("RGBA", (len(shots) * w + (len(shots) - 1) * gap, h), (0, 0, 0, 0))
    for i, s in enumerate(shots):
        im.paste(s, (i * (w + gap), 0))
    im.save(IMG / out)
    print(out, im.size)


SW.mkdir(parents=True, exist_ok=True)
grade = arr(gfx, "GRADE")
for n, c in zip(["green", "lime", "yellow", "orange", "red", "pink"], grade):
    swatch(f"grade-{n}", c)
for n, c in zip(["asphalt", "cobbles", "gravel", "trail"], arr(gfx, "SURF")):
    swatch(f"surface-{n}", c)
swatch("surface-unknown", const("SURF_UNKNOWN_BG"), hatch=const("SURF_UNKNOWN_HATCH"))
for i, c in enumerate(arr(zones, "COLORS")):
    swatch(f"zone-{i + 1}", c)
swatch("white", const("FG"))
swatch("grey", const("SUBTLE"))
swatch("green", grade[0])
swatch("red", const("HEADWIND"))
swatch("yellow", const("OFF"))
swatch("cyan", const("DIST"))
swatch("off-route", const("BG_OFF"))
for n in ["NIGHT", "TWILIGHT", "GOLDEN", "DAY"]:
    swatch(f"day-{n.lower()}", const(n))

strip(["garmin-data", "garmin-climb"], "readme-garmin.png")
strip(["route", "heart", "daylight"], "readme-screens.png")
strip(["climb", "climb-ahead", "climbs-list"], "readme-climbs.png")
strip(["off-route", "off-heart", "off-daylight"], "readme-off-route.png")
